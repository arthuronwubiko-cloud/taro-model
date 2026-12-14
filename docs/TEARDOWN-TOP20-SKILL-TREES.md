# Legends of the Taros — Top-20 Skill Tree Teardown & Constellation UX Blueprint (Mode A + Mode B)

> **Methodology:** `game-teardown-studio` **Mode A (Teardown)** + **Mode B (Integration)** + **21 Laws of UX (`lawsofux.com`)**.
> **Scope Boundary:** Design analysis from documented developer talks, official wikis, patch notes, and public UI/UX reference breakdowns. Zero copyrighted names, lore, layouts, code, icons, or numeric tables are copied into *Legends of the Taros*.
> **Evidence Legend:**
> - `[Documented]` — Verified in official patch notes, GDC/postmortem talks, official wikis, or publisher documentation.
> - `[Observed]` — Observed in public gameplay documentation, UI screenshots, and controller/PC showcase breakdowns.
> - `[Inferred]` — Analytical synthesis of why the UX pattern succeeds or fails under cognitive/input constraints.
>
> **Taros Target Architecture (`SkillTreeSystem` + `SkillTreeConstellation`):**
> - **5 Pillars (`BRANCH_ORDER`):** `combat` (*I. Vanguard & Brawler*), `grapple` (*II. Grapple & Acrobatics*), `waypoint` (*III. Waypoint & Astral Mobility*), `arcane` (*IV. Arcane Pathway & Spell-Weaving*), `aura` (*V. Aura (Haki), Bloodline & Survival*).
> - **45-Node Radial DAG:** 9 nodes per branch (`1` Tier-1 Root -> `2` Tier-2 Forks -> `4` Tier-3 Specializations -> `2` Tier-4 Build-Defining Keystones).
> - **Respec & Economy Rules:** Leaf-node undo = `15g` (`LEAF_REFUND_GOLD`, free in Creative), Full Respec = `50g` (`FULL_RESPEC_GOLD`, free in Creative), anti-orphan prerequisite protection (`is_leaf_node`).
> - **Engine Floor:** Godot 4.3+ (`GL Compatibility`), `1280×720` base viewport, mouse + keyboard + gamepad (`L1`/`R1` branch cycling, D-pad/stick spatial navigation), WCAG 2.1 AA (`>= 4.5:1` contrast, `>= 44×44 px` touch/click targets, zero color-only state encoding).

---

## 1. Executive Synthesis & Mode B Ranking Table

Every candidate mechanism extracted from the 20 benchmark RPGs is scored on the Mode B Weighted Fit Formula:

$$\text{Fit Score} = (\text{Impact} \times 3) + (\text{Fit} \times 3) + (\text{CostInv} \times 2) + (\text{RiskInv} \times 2) \quad (\text{Max } = 50)$$

where `CostInv` (`5 = cheap/low-overhead`) and `RiskInv` (`5 = safe/zero-scope-bloat`) invert implementation cost and balance/IP risk.

| Rank | Benchmark Title | Top Reusable Mechanism | Impact | Fit | CostInv | RiskInv | Weighted Score (/50) | Taros Destination |
|---:|---|---|---:|---:|---:|---:|---:|---|
| 1 | **Grim Dawn (Devotion)** | Illuminating constellation emblems + search-by-stat highlight | 5 | 5 | 4 | 5 | **48** | `SkillTreeConstellation` radial sectors + `search_nodes()` |
| 2 | **Cyberpunk 2077 2.0** | Clean pillar grouping + action-unlocking notables + single-node undo | 5 | 5 | 4 | 5 | **48** | 5-branch DAG + `refund_leaf_node()` + tactical tags |
| 3 | **Path of Exile 1 / 2** | Shortest-path route planner + keystone identity + searchable passive graph | 5 | 5 | 4 | 4 | **46** | `get_unlock_path()`, `unlock_path_to()`, planned Bezier glow |
| 4 | **Hades (Mirror of Night)** | Compact high-impact duality + cheap iterative respec | 5 | 5 | 5 | 4 | **47** | Left/Right Tier-2 forks + `15g` leaf / `50g` full respec |
| 5 | **The Elder Scrolls V: Skyrim** | Sky-map radial star constellations + clear mastery progression | 4 | 5 | 4 | 5 | **45** | `_ConstellationCanvas` starfield + `get_branch_mastery_progress()` |
| 6 | **Borderlands 3** | Active skill augmentation + live build summary comparison | 5 | 4 | 4 | 4 | **43** | `[Z/X/C/G/U/V]` augment tags + `get_build_summary()` |
| 7 | **God of War Ragnarök** | Action-verb skill mastery & crisp tactical preview inspector | 4 | 5 | 4 | 4 | **43** | Right-hand Tactical Inspector + prerequisite checklist |
| 8 | **Sekiro: Shadows Die Twice** | Core combat verb unlocks (Mikiri/parry/counter) over flat +1% math | 5 | 5 | 4 | 4 | **44** | Combat & Grapple nodes gating `[Z/X/C/F/Q]` mechanics |
| 9 | **Ghost of Tsushima** | Diegetic stance/technique clarity & controller-first navigation | 4 | 5 | 4 | 4 | **43** | D-pad directional focus + `L1`/`R1` branch cycling |
| 10 | **Final Fantasy X (Expert Grid)** | Shared interconnected spatial topology & deliberate crossroads | 4 | 4 | 4 | 4 | **40** | Dual-input Tier-4 Keystones converging sub-branches |
| 11 | **Diablo II / IV** | Distinct node silhouette tiers (Minor / Notable / Keystone) + keyword filter | 4 | 4 | 4 | 4 | **40** | Octagon / Circle / Diamond / 8-Pt Star node geometry |
| 12 | **Nioh 2** | Active combat stance + Ki/Spirit recovery synergy nodes | 4 | 4 | 4 | 4 | **40** | `p_siphon`, `c_dodge`, `w_blink_cd` combat flow nodes |
| 13 | **Monster Hunter World / Wilds** | Build-focused skill tag aggregation & active bonus readout | 4 | 4 | 4 | 4 | **40** | `get_node_tags()` + Live Active Build Summary drawer |
| 14 | **Clair Obscur / Persona 5 / Metaphor** | Archetype/Lineage synergy + high-craft typographic hierarchy | 4 | 4 | 3 | 4 | **38** | `TarosUITheme` Victorian-occult tokens + Seq `9->0` synergy |
| 15 | **Horizon Forbidden West** | Weapon-technique / Valor Surge specialization clarity | 4 | 4 | 4 | 4 | **38** | Branch-tag chips (`Grapple/Glide`, `Crit/Parry`, `Keystone`) |
| 16 | **Baldur's Gate 3 / Dragon Age** | Tactile archetype title & non-combat utility/diplomacy nodes | 4 | 4 | 4 | 4 | **38** | `a_diplomat`, `w_compass`, `archetype_title` synthesis |
| 17 | **Divinity: Original Sin II** | Cross-school Spell-Weave / surface combination payoffs | 4 | 4 | 3 | 4 | **37** | `p_weave`, `p_key_archon`, hybrid branch titles |
| 18 | **The Witcher 3** | Active-slot vs passive-synergy framing without bloated clutter | 4 | 4 | 3 | 4 | **37** | Focused 45-node budget + active vs passive tag filtering |
| 19 | **Assassin's Creed Valhalla** | Color-blind safe silhouette + sector-oriented constellation clusters | 3 | 4 | 4 | 4 | **37** | 5 radial `72°` sectors + multi-encoded edge dashes/icons |
| 20 | **Salt & Sanctuary** | Directional graph node inspection without forced sequential clicks | 3 | 4 | 4 | 4 | **37** | Hover/focus deeper node -> automatic `get_unlock_path()` preview |

---

## 2. Mode A + Mode B Teardowns (All 20 Benchmark Skill-Tree RPGs)

### 01. Path of Exile 1 / 2
- **Sources:** Official Path of Exile 1 & 2 Passive Skill Tree documentation & GDC build-planning talks (`pathofexile.com`) `[Documented]`; public PoE 2 node search & path-highlighting UI showcases `[Observed]`.
- **Pillars:** *Build Freedom*, *Keystone Trade-offs*, *Graph Scale*.
- **Loops:** Core (`10–30s`: skill/flask rotation in combat) · Session (`map/zone clear -> passive point allocation -> gear/gem check`) · Long (`130+ point endgame optimization -> Ascendancy/Keystone synthesis`).

| # | Feature | What It Does | Why It Works | Impact | Distinct | Mechanism (Reusable) | Expression (Do NOT Copy) | Evidence |
|---|---|---|---|---:|---:|---|---|---|
| 1 | **Shortest-Path Route Preview** | Hovering any distant node highlights the cheapest prerequisite chain to reach it | Eliminates manual graph tracing in deep trees | 5 | 4 | Compute missing topological prerequisite chain & total cost on hover/focus | PoE attribute travel circles & exact pathfinding UI skins | `[Observed]` |
| 2 | **Search-by-Keyword Highlight** | Typing `"crit"`, `"life"`, or `"speed"` pulses matching nodes and dims non-matches | Prevents Choice Overload across large node sets | 5 | 4 | Case-insensitive tag/text index + dim non-matching nodes on canvas | PoE search bar frame & red pulsing aura ring | `[Documented]` |
| 3 | **Build-Defining Keystones** | Terminal large nodes rewrite mechanical rules (not just +5% stats) | Gives builds an unmistakable identity & goal gradient | 5 | 5 | Tier-4 capstones unlock rule-changing triggers (`c_key_duelist`, `w_key_void`) | PoE Keystone names/flavors (Chaos Inoculation, etc.) | `[Documented]` |
| 4 | **Node Size Hierarchy** | Small travel, medium notable, large keystone silhouettes | Instant visual parsing before reading tooltips | 4 | 4 | Distinct geometric shapes & radii per tier (`Octagon / Circle / Diamond / Star`) | PoE metallic ring frames | `[Observed]` |

- **Mode B Fit Score:** Impact `5×3` + Fit `5×3` + CostInv `4×2` + RiskInv `4×2` = **46 / 50**.
- **Transformations:**
  - *Constrain:* Cap Taros at `45` purposeful nodes across `5` radial sectors (eliminating empty "+10 stat" filler travel nodes).
  - *Recombine:* Pair PoE's hover route highlight with single-click `unlock_path_to(target_id)` atomic execution when SP suffices.
  - *Re-theme:* Express conduits as Victorian brass & occult violet astrolabe filaments.
- **Playtest Pass/Fail Question:** *Can a player hover any locked Tier-4 Keystone and understand within 2 seconds exactly which nodes and total SP are required to reach it?*
- **Cut Line:** Drop multi-route shortest-path tie-breaking heuristics; Taros's 9-node per-branch DAG has a deterministic topological chain via `get_unlock_path()`.
- **Taros Mapping:** `SkillTreeSystem.get_unlock_path()`, `get_unlock_path_cost()`, `unlock_path_to()`, `search_nodes()`; Dual-stroke Bezier Planned Route glow + SP route badge in `SkillTreeConstellation`.

---

### 02. Final Fantasy X (Expert Sphere Grid)
- **Sources:** Final Fantasy X HD Remaster official manual & Sphere Grid strategy documentation `[Documented]`; Expert Sphere Grid topology maps `[Observed]`.
- **Pillars:** *Spatial Crossroads*, *Shared Canvas*, *Role Pivoting*.
- **Loops:** Core (`turn-based tactical command`) · Session (`AP threshold -> Sphere Level -> grid move & activate`) · Long (`converge across adjacent character specialties`).

| # | Feature | What It Does | Why It Works | Impact | Distinct | Mechanism (Reusable) | Expression (Do NOT Copy) | Evidence |
|---|---|---|---|---:|---:|---|---|---|
| 1 | **Interconnected Radial Grid** | All paths coexist on one navigable celestial board | Creates macro spatial memory of build growth | 4 | 5 | Single unified canvas housing all branches in radial sectors | FFX Sphere lock levels & AP movement counters | `[Documented]` |
| 2 | **Convergent Crossroads** | Dual-branch prerequisites meet at high-value milestone hubs | Rewards committing across complementary forks | 4 | 4 | Dual-input Tier-4 Keystones requiring both Tier-3 sub-branches | FFX Lv.3/Lv.4 Key Spheres | `[Observed]` |
| 3 | **Whole-Board Zoom Out** | Camera zooms from local cluster out to full constellation overview | Satisfies Zeigarnik curiosity about distant capstones | 4 | 4 | Smooth wheel/button zoom (`0.42x–1.85x`) + branch focus snap | FFX translucent blue-sphere backdrop | `[Observed]` |

- **Mode B Fit Score:** Impact `4×3` + Fit `4×3` + CostInv `4×2` + RiskInv `4×2` = **40 / 50**.
- **Transformations:**
  - *Abstract:* Keep unified whole-board spatial awareness without per-step "Sphere Level movement" currency friction.
  - *Constrain:* Replace free-roaming node locks with clear 2-input Tier-4 Keystone convergence (`["c_breaker", "c_slam"]`, etc.).
- **Playtest Pass/Fail Question:** *Does zooming out to `All` reveal how all 5 branches relate around the central Sequence core without overlapping labels?*
- **Cut Line:** Do not add cross-branch bridge edges until post-launch expansion; keep each of the 5 sectors visually clean (`72°` radial wedges).
- **Taros Mapping:** `SkillTreeConstellation` `"All"` whole-wheel zoom + convergent Bezier splines into Tier-4 Keystones.

---

### 03. The Elder Scrolls V: Skyrim
- **Sources:** Skyrim Creation Kit perk-tree documentation (`uesp.net` / official guide) `[Documented]`; Skyrim radial constellation sky-backdrop breakdowns `[Observed]`.
- **Pillars:** *Astral Immersion*, *Diegetic Sky*, *Playstyle Emergence*.
- **Loops:** Core (`combat/stealth/magic action -> skill XP`) · Session (`level up -> choose perk constellation`) · Long (`master multiple interlocking skill stars`).

| # | Feature | What It Does | Why It Works | Impact | Distinct | Mechanism (Reusable) | Expression (Do NOT Copy) | Evidence |
|---|---|---|---|---:|---:|---|---|---|
| 1 | **Astral Starfield Constellations** | Skills float over a deep night sky forming recognizable star patterns | Turns stat menus into atmospheric world-building | 4 | 5 | Dark obsidian starfield + geometric sector constellations | Skyrim Warrior/Mage/Thief nebula clouds | `[Observed]` |
| 2 | **Illuminated Star Activation** | Unlocking a node turns a dim star into a blazing beacon connected by light beams | Immediate Peak-End sensory reward on every point spent | 4 | 4 | Glowing star nodes + illuminated Bezier conduits on unlock | Skyrim gold-white sky shimmer & drum SFX | `[Observed]` |
| 3 | **Radial Panning Camera** | Rotating/panning across sectors feels like navigating a celestial chart | Makes switching branches feel continuous rather than tabbed | 4 | 4 | Pan/zoom 2D world canvas + sector focus buttons | Skyrim 3D camera sweep across sky dome | `[Inferred]` |

- **Mode B Fit Score:** Impact `4×3` + Fit `5×3` + CostInv `4×2` + RiskInv `5×2` = **45 / 50**.
- **Transformations:**
  - *Re-theme:* Shift Skyrim's Nordic nebula into Taros's Victorian brass astrolabe & occult violet star chart.
  - *Constrain:* Support instant `All` / Branch-pill snaps and reduced-motion static rendering (`settings_system.reduced_motion`) so panning never causes motion discomfort.
- **Playtest Pass/Fail Question:** *Can a player locate any of the 5 branches within 1 click or 1 `[L1]/[R1]` press without losing orientation on the starfield?*
- **Cut Line:** Keep the canvas 2D `_draw()` (zero extra 3D SubViewport overhead on 8 GB / Iris Plus floor).
- **Taros Mapping:** `_ConstellationCanvas._draw()` starfield, radial astrolabe rings, and branch focus camera framing.

---

### 04. Cyberpunk 2077 (Update 2.0)
- **Sources:** CD PROJEKT RED Update 2.0 Perk Overhaul patch notes & official Build Planner (`cyberpunk.net/build-planner`) `[Documented]`; Perk UI layout & refund showcases `[Observed]`.
- **Pillars:** *Playstyle Identity*, *Zero Filler*, *Instant Respec*.
- **Loops:** Core (`dash/parry/quickhack combat`) · Session (`gig -> Perk Point -> new combat move`) · Long (`Tier 20 Capstone synergy`).

| # | Feature | What It Does | Why It Works | Impact | Distinct | Mechanism (Reusable) | Expression (Do NOT Copy) | Evidence |
|---|---|---|---|---:|---:|---|---|---|
| 1 | **Zero-Filler Active Perks** | Update 2.0 replaced `+3% damage` nodes with mechanical verbs (air-dash, deflect, finishers) | Every point tangibly changes how the next 30 seconds feel | 5 | 5 | Gate combat verbs & multipliers behind visible tactical tags (`Active Skill`, `Crit/Parry`) | Cyberpunk attribute names (Reflexes/Cool) & neon glitch UI | `[Documented]` |
| 2 | **Single-Node Leaf Refund** | Right-click/refund any leaf perk out of combat for free experimentation | Encourages playful build iteration without respec anxiety | 5 | 4 | Leaf-node anti-orphan refund (`is_leaf_node` + `refund_leaf_node`) | Cyberpunk free any-time perk refund | `[Documented]` |
| 3 | **Pillar Grouping & Sub-Forks** | Trees divide visibly into 2–3 sub-specializations inside one screen | Reduces Miller's-Law cognitive load (`<= 5` pillars, `<= 3` sub-forks) | 5 | 4 | Each branch splits Left/Right (`Tier 2 Fork`) into distinct playstyles | Cyberpunk yellow/cyan hex cards | `[Observed]` |

- **Mode B Fit Score:** Impact `5×3` + Fit `5×3` + CostInv `4×2` + RiskInv `5×2` = **48 / 50**.
- **Transformations:**
  - *Constrain:* Keep Taros's balanced economy (`15g` leaf undo / `50g` full respec in Survival, `Free` in Creative Mode) while preserving exact anti-orphan prerequisite protection.
  - *Recombine:* Pair Cyberpunk's clear Left/Right specialization forks with PoE's route planner.
- **Playtest Pass/Fail Question:** *If a player unlocks a Tier-3 node and decides they prefer the sibling fork, can they undo the leaf in 1 click without losing unrelated points?*
- **Cut Line:** Keep leaf refund single-node at a time (`is_leaf_node`) rather than auto-cascading whole sub-trees silently, preventing accidental mass refunds.
- **Taros Mapping:** `SkillTreeSystem.is_leaf_node()`, `refund_leaf_node()`, `get_node_tags()`, Inspector `Refund Leaf` button with clear anti-orphan hint.

---

### 05. The Witcher 3: Wild Hunt
- **Sources:** Official Witcher 3 Character / Mutagen system documentation & Next-Gen Update 4.0 notes `[Documented]`; Skill panel grid observations `[Observed]`.
- **Pillars:** *Tactical Preparation*, *School Synergy*, *Mutagen Resonance*.
- **Loops:** Core (`sword/sign/dodge duel`) · Session (`contract -> ability point -> prepare loadout`) · Long (`Grandmaster & Mutation synergy`).

| # | Feature | What It Does | Why It Works | Impact | Distinct | Mechanism (Reusable) | Expression (Do NOT Copy) | Evidence |
|---|---|---|---|---:|---:|---|---|---|
| 1 | **Branch Color + Category Resonance** | Grouping Combat, Signs, Alchemy, and General into crisp distinct accents reinforces synergy | Makes hybrid vs pure builds immediately legible | 4 | 4 | Color + icon-coded branch grouping + dominant build synergy calculation | Witcher Red/Blue/Green/Yellow mutagen diamonds | `[Documented]` |
| 2 | **Progression Rank Thresholds** | Higher tiers unlock meaningfully alongside character growth | Paces power spikes across the campaign | 4 | 3 | Couple Skill Tree build summary with `ProgressionSystem.sequence_rank` (`9->0`) | Witcher level-point skill slot locking | `[Inferred]` |

- **Mode B Fit Score:** Impact `4×3` + Fit `4×3` + CostInv `3×2` + RiskInv `4×2` = **38 / 50**.
- **Transformations:**
  - *Invert:* Instead of locking already-unlocked Taros nodes behind equippable slots (which adds menu tedium), keep all 45 unlocked nodes *always active* and surface synergy in the **Live Active Build Summary** drawer (`get_build_summary()`).
  - *Re-theme:* Express cross-pillar resonance through Taros's Sequence `9 -> 0` Pathway Synergy readout.
- **Playtest Pass/Fail Question:** *Does the Live Build Summary clearly communicate active combat/arcane/aura multipliers without forcing players to "equip" unlocked passives into finite slots?*
- **Cut Line:** Reject finite active-slot equip restrictions; all unlocked Taros nodes stay permanently active.
- **Taros Mapping:** `SkillTreeSystem.get_build_summary(progression)` Sequence synergy summary + multi-branch archetype title.

---

### 06. Sekiro: Shadows Die Twice
- **Sources:** Sekiro Esoteric Text skill tree documentation (`sekiroshadowsdietwice.wiki.fextralife.com`) & combat design talks `[Documented]`; Shinobi/Ashina skill screen UI `[Observed]`.
- **Pillars:** *Deflect Mastery*, *Earned Techniques*, *Zero Bloat*.
- **Loops:** Core (`attack / deflect / Mikiri counter`) · Session (`boss attempt -> Skill Point -> learn counter technique`) · Long (`master all Combat Arts`).

| # | Feature | What It Does | Why It Works | Impact | Distinct | Mechanism (Reusable) | Expression (Do NOT Copy) | Evidence |
|---|---|---|---|---:|---:|---|---|---|
| 1 | **Verb-First Combat Unlocks** | Nodes unlock concrete defensive/offensive counters (mid-air deflect, grapple attack) | Every node visibly expands combat agency | 5 | 5 | Gate `[Z/X/C]` finishers, parry wideners (`c_parry`), and grapple attacks (`g_zip`) in the tree | Sekiro Mikiri Counter & Ashina Esoteric scroll art | `[Documented]` |
| 2 | **Lean 9–12 Node Scrolls** | Compact branch pages never overwhelm new players with walls of arithmetic | Honors Hick's & Miller's Laws | 5 | 4 | `9` nodes per branch (`5 × 9 = 45`), clean 4-tier visual cadence | Sekiro scroll ink brushwork | `[Observed]` |

- **Mode B Fit Score:** Impact `5×3` + Fit `5×3` + CostInv `4×2` + RiskInv `4×2` = **44 / 50**.
- **Transformations:**
  - *Abstract:* Separate active-verb nodes (`Active Skill`, `Crit/Parry`, `Grapple/Glide`) with explicit tactical tag pills so players find combat verbs immediately.
  - *Re-theme:* Victorian Vanguard & Tether Acrobat motifs replacing Sengoku scrolls.
- **Playtest Pass/Fail Question:** *Can a player click the `Crit/Parry` or `Active Skill` filter chip and immediately spot every node that upgrades `[F]` Parry, `[Q]` Dodge, or `[Z/X/C]` skills?*
- **Cut Line:** Keep node descriptions concise (1–2 crisp lines with exact `%` and `[Key]` bindings).
- **Taros Mapping:** `get_node_tags()` (`"Active Skill"`, `"Crit/Parry"`, `"Guard Break"`) + `c_root`, `c_parry`, `c_dodge`, `g_zip`, `c_key_duelist`.

---

### 07. Borderlands 3
- **Sources:** Official Borderlands 3 Vault Hunter Skill Trees (`borderlands.com/en-US/game-info/`) `[Documented]`; Action Skill + Augment UI layout `[Observed]`.
- **Pillars:** *Build Archetypes*, *Action Augments*, *Capstones*.
- **Loops:** Core (`shoot / action skill / loot`) · Session (`level up -> descend 1 branch -> unlock augment`) · Long (`Capstone + cross-tree secondary dips`).

| # | Feature | What It Does | Why It Works | Impact | Distinct | Mechanism (Reusable) | Expression (Do NOT Copy) | Evidence |
|---|---|---|---|---:|---:|---|---|---|
| 1 | **Action-Skill Augmentation** | Branch tiers visibly modify `[Z/X/C]` signature abilities alongside passives | Connects tree investment directly to hotbar presses | 5 | 4 | Tag nodes modifying `[Z]/[X]/[C]/[G]` with `Active Skill` + clear `[Key]` callouts | Borderlands hexagonal/chevron icon tiles | `[Documented]` |
| 2 | **Tier Progress Bar Gate** | Visual progress indicator shows how deep you have invested in each pillar | Creates strong Goal-Gradient motivation toward capstones | 4 | 4 | Branch Mastery `X/9` progress bars with keystone milestone markers | Borderlands 5-point-per-row vertical meter | `[Observed]` |

- **Mode B Fit Score:** Impact `5×3` + Fit `4×3` + CostInv `4×2` + RiskInv `4×2` = **43 / 50**.
- **Transformations:**
  - *Constrain:* Replace 5-rank incremental points (`1/5 .. 5/5`) with crisp binary `1 SP` / `2 SP` nodes so every point feels decisive.
  - *Recombine:* Pair Borderlands' vertical Goal-Gradient branch mastery meter with radial constellation sectors.
- **Playtest Pass/Fail Question:** *Do the 5 Goal-Gradient `X/9` mastery bars motivate players to push toward a branch's `9/9` mastery illumination?*
- **Cut Line:** Avoid multi-rank point sinks (`0/5`); keep binary unlocks (`cost: 1` or `2`).
- **Taros Mapping:** `get_branch_mastery_progress(branch)` + Goal-Gradient branch mastery panel in `SkillTreeConstellation`.

---

### 08. Diablo II / Diablo IV
- **Sources:** Blizzard Diablo IV Skill Tree developer blogs & Patch 2.0 updates (`news.blizzard.com`) `[Documented]`; Diablo IV node-shape & keyword-search UI `[Observed]`.
- **Pillars:** *Readable Archetypes*, *Keyword Search*, *Iterative Respec*.
- **Loops:** Core (`builder -> spender -> cooldown`) · Session (`dungeon clear -> skill point -> refund/swap`) · Long (`Keystone Passive synergy`).

| # | Feature | What It Does | Why It Works | Impact | Distinct | Mechanism (Reusable) | Expression (Do NOT Copy) | Evidence |
|---|---|---|---|---:|---:|---|---|---|
| 1 | **Shape-Encoded Node Tiers** | Squares, circles, diamonds, and ornate keystones encode role by silhouette alone | Passes WCAG "no info by color alone" immediately | 5 | 4 | Distinct polygon shapes: Tier 1 Octagon, Tier 2 Circle, Tier 3 Diamond, Tier 4 8-Pt Star | Diablo IV gothic blood/iron socket art | `[Observed]` |
| 2 | **Keyword Chip Filtering** | One-click filter pills highlight nodes matching mechanical keywords (`Crit`, `Shield`, etc.) | Faster than typing on controller or mobile | 4 | 4 | Toggleable Tactical Tag Chips (`Keystone`, `Active Skill`, `Crit/Parry`, etc.) | Diablo IV skill-tag search drawer | `[Documented]` |
| 3 | **Single-Node & Full Refund** | Supports both surgical 1-node gold refund and full tree reset | Prevents soft-locks while giving gold an early sink | 4 | 3 | `refund_leaf_node()` (`15g`) + 2-click inline confirmed `respec_all()` (`50g`) | Diablo IV gold scaling curves | `[Documented]` |

- **Mode B Fit Score:** Impact `4×3` + Fit `4×3` + CostInv `4×2` + RiskInv `4×2` = **40 / 50**.
- **Transformations:**
  - *Abstract:* Adopt geometric tier silhouettes + tag-chip filtering cleanly inside `SkillTreeConstellation`.
  - *Constrain:* Use 2-click inline confirmation (`Arm -> Confirm/Cancel`) for Full Respec instead of a blocking dialog popup (Postel's & Tesler's Laws).
- **Playtest Pass/Fail Question:** *If palette colors are converted to grayscale, can a tester still distinguish Tier 1–4 nodes and Locked / Available / Unlocked states purely by shape, line dashes, and glyphs?*
- **Cut Line:** Defer multi-loadout preset save slots ("Armory") until post-vertical-slice; keep single-tree respec ultra-fast.
- **Taros Mapping:** Vector polygon node silhouettes + padlock/checkmark/star glyphs + tag chips + 2-click inline Full Respec.

---

### 09. Divinity: Original Sin II
- **Sources:** Larian Studios Divinity: Original Sin II Official Manual & Wiki (`divinityoriginalsin2.wiki.fextralife.com`) `[Documented]`; multi-school synergy guides `[Observed]`.
- **Pillars:** *Elemental Synergy*, *Cross-School Mixing*, *Tactical Freedom*.
- **Loops:** Core (`AP positioning & spell combo`) · Session (`combat encounter -> level up -> ability/talent`) · Long (`hybrid multi-school builds`).

| # | Feature | What It Does | Why It Works | Impact | Distinct | Mechanism (Reusable) | Expression (Do NOT Copy) | Evidence |
|---|---|---|---|---:|---:|---|---|---|
| 1 | **Cross-Branch Combo Synergies** | Mixing physical + magical trees yields multiplicative combo payoffs | Rewards creative hybrid experimentation over linear monoclasses | 4 | 5 | Explicit Spell-Weave & cross-branch multipliers (`p_weave`, `p_key_archon`, `w_blink_dmg`) | DOS2 elemental surface pools & source points | `[Documented]` |
| 2 | **Synthesized Archetype Naming** | System summarizes mixed investments into a cohesive build identity | Celebrates player creativity in the build sheet | 4 | 4 | Dynamic `archetype_title` computed from dominant + secondary branches / keystones | DOS2 preset class titles (Battlemage, Enchanter) | `[Inferred]` |

- **Mode B Fit Score:** Impact `4×3` + Fit `4×3` + CostInv `3×2` + RiskInv `4×2` = **38 / 50**.
- **Transformations:**
  - *Recombine:* Pair DOS2 hybrid synergy with Taros's `get_build_summary()` archetype title generator (`"Vanguard-Arcane Battlemage"`, `"Sky Reaper Acrobat"`, etc.).
  - *Constrain:* Keep individual branch depth clean (`9` nodes) so hybrid builds don't dilute power prematurely.
- **Playtest Pass/Fail Question:** *When a player invests 3+ points across two branches (e.g. `combat` + `arcane`), does the Live Build Summary update their `archetype_title` dynamically?*
- **Cut Line:** Do not introduce hidden prerequisite locks between different branches (`combat` nodes stay independent of `arcane` nodes, interacting via gameplay + build summary).
- **Taros Mapping:** `SkillTreeSystem.get_build_summary()` hybrid archetype titles + Spell-Weave stat aggregation.

---

### 10. Hades (Mirror of Night)
- **Sources:** Supergiant Games *Hades* Noclip documentary & Mirror of Night wiki documentation `[Documented]`; Mirror purple/emerald toggle UI `[Observed]`.
- **Pillars:** *Meaningful Duality*, *Fast Iteration*, *Crisp Contrast*.
- **Loops:** Core (`dash-strike room clear`) · Session (`run -> Darkness -> Mirror upgrade`) · Long (`unlock both sides of every talent`).

| # | Feature | What It Does | Why It Works | Impact | Distinct | Mechanism (Reusable) | Expression (Do NOT Copy) | Evidence |
|---|---|---|---|---:|---:|---|---|---|
| 1 | **Left/Right Bifurcated Choices** | Each tier offers contrasting tactical approaches (e.g., burst vs sustain) | Maximizes decision density with minimal clutter | 5 | 5 | Every Taros Tier-2 fork (`Left Fork` vs `Right Fork`) expresses a genuine playstyle split | Hades red/green Chthonic mirror flip buttons | `[Documented]` |
| 2 | **High-Contrast Dark Surface** | Deep charcoal-obsidian panel with radiant accent borders & clear numerals | Effortless legibility at a glance between action beats | 5 | 4 | `#12141A` Obsidian + `#1B1F2A` Slate + `#EAE0CC` Parchment + `#9E66FA` Violet tokens | Hades underworld gold-leaf filigree | `[Observed]` |

- **Mode B Fit Score:** Impact `5×3` + Fit `5×3` + CostInv `5×2` + RiskInv `4×2` = **47 / 50**.
- **Transformations:**
  - *Recombine:* Express Hades' tactical duality inside Taros's Tier-2 Left/Right forks (`Crushing Cleave` vs `Claw & Fist Tempo`, etc.) while keeping both sides ultimately unlockable for endgame completionists (`9/9` Mastery).
  - *Re-theme:* Victorian brass & occult violet palette (`TarosUITheme`).
- **Playtest Pass/Fail Question:** *Are the two Tier-2 forks in each branch immediately distinguishable as distinct tactical playstyles in the canvas layout and inspector?*
- **Cut Line:** Keep Tier-2 forks mutually compatible (unlocking one does NOT permanently lock out the other; players can dip one early and complete `9/9` later).
- **Taros Mapping:** Symmetrical Left/Right radial geometry (`-16°` vs `+16°`) + `TarosUITheme` high-contrast palette.

---

### 11. Ghost of Tsushima
- **Sources:** Sucker Punch GDC UX/combat talks & official Ghost of Tsushima Legends/Techniques guides `[Documented]`; Techniques menu UI `[Observed]`.
- **Pillars:** *Minimalist Clarity*, *Stance Fluidity*, *Controller Ergonomics*.
- **Loops:** Core (`parry / stance-swap / strike`) · Session (`liberate camp -> Technique Point -> unlock counter`) · Long (`master Ghost & Samurai branches`).

| # | Feature | What It Does | Why It Works | Impact | Distinct | Mechanism (Reusable) | Expression (Do NOT Copy) | Evidence |
|---|---|---|---|---:|---:|---|---|---|
| 1 | **Controller-First Tree Navigation** | Bumpers switch top categories while D-pad steps cleanly across nodes | Gamepad navigation feels native, never like a simulated mouse cursor | 5 | 5 | `L1`/`R1` branch focus cycling + vector-scored D-pad/Arrow spatial node hopping | Ghost of Tsushima ink-wash banners & katana cursors | `[Observed]` |
| 2 | **Diegetic Binding Callouts** | Every technique explicitly prints its exact combat input (`[F]`, `[Q]`, `[Z/X/C]`) | Zero confusion between passive stat boosts and active inputs | 4 | 4 | Explicit keybind chips & button-prompt adaptation via `SettingsSystem.get_prompt_style()` | Ghost stance icon cards | `[Documented]` |

- **Mode B Fit Score:** Impact `4×3` + Fit `5×3` + CostInv `4×2` + RiskInv `4×2` = **43 / 50**.
- **Transformations:**
  - *Abstract:* Implement directional spatial graph navigation (`_move_selection_dir`) that works seamlessly with Arrow keys, `WASD`, and Gamepad D-pad.
  - *Re-theme:* Adapt prompt hints dynamically (`LB/RB`, `L1/R1`, `L/R`) using `ControllerConfig`.
- **Playtest Pass/Fail Question:** *Can a player navigate from `c_root` to `c_key_duelist`, inspect prerequisites, and unlock the node using ONLY keyboard or gamepad (`0` mouse clicks)?*
- **Cut Line:** Do not force analog virtual-cursor emulation on gamepad; discrete node-to-node spatial focus is faster and passes Fitts's Law cleanly.
- **Taros Mapping:** `SkillTreeConstellation._move_selection_dir()`, `L1`/`R1` branch cycling, `Enter`/`Space`/`Cross` unlock trigger.

---

### 12. Horizon Forbidden West
- **Sources:** Guerrilla Games official Skill Tree & Valor Surge blog (`playstation.com`) `[Documented]`; 6-tree weapon/traversal UI `[Observed]`.
- **Pillars:** *Role Specialization*, *Valor Peaks*, *Guided Clarity*.
- **Loops:** Core (`weak-point scan / grapple / elemental shot`) · Session (`hunt -> skill points -> upgrade weapon stamina/surge`) · Long (`unlock Valor Surge Tier 3`).

| # | Feature | What It Does | Why It Works | Impact | Distinct | Mechanism (Reusable) | Expression (Do NOT Copy) | Evidence |
|---|---|---|---|---:|---:|---|---|---|
| 1 | **Cross-Role Pillar Clarity** | Separates Warrior, Infiltrator, Machine Master, Survivor cleanly by role | Players immediately know which tree matches their playstyle fantasy | 4 | 4 | 5 crisp role pillars (`Vanguard`, `Grapple`, `Waypoint`, `Arcane`, `Aura`) with clear titles | Horizon tribal hexagon icons & teal holographic background | `[Documented]` |
| 2 | **Active Technique Tagging** | Highlights nodes unlocking active skills vs passive upkeep | Prevents burying active gameplay tools inside passive lists | 4 | 4 | `"Active Skill"` filter chip + inspector tag pills | Horizon Valor Surge meter icon | `[Observed]` |

- **Mode B Fit Score:** Impact `4×3` + Fit `4×3` + CostInv `4×2` + RiskInv `4×2` = **38 / 50**.
- **Transformations:**
  - *Constrain:* Consolidate Horizon's 6 larger trees (~160 nodes) down to Taros's tight `5 × 9 = 45` nodes so players experience peak build density without bloat.
- **Playtest Pass/Fail Question:** *Does clicking a single branch pill or tag chip surface every active traversal/combat skill within 1 second?*
- **Cut Line:** Skip separate "Valor Surge" equip toggles; keep all unlocked Keystones automatically active.
- **Taros Mapping:** `BRANCH_TITLES`, `"Active Skill"` & `"Grapple/Glide"` tag filter chips.

---

### 13. God of War Ragnarök
- **Sources:** Santa Monica Studio combat/skill UI breakdowns `[Documented]`; Skill Upgrade + Mod Token Inspector panel `[Observed]`.
- **Pillars:** *Tactile Inspector*, *Mastery Milestones*, *Combat Rhythm*.
- **Loops:** Core (`axe/blade/shield combos`) · Session (`encounter -> XP -> purchase move -> progress skill mastery`) · Long (`Gold Mastery Mod Token`).

| # | Feature | What It Does | Why It Works | Impact | Distinct | Mechanism (Reusable) | Expression (Do NOT Copy) | Evidence |
|---|---|---|---|---:|---:|---|---|---|
| 1 | **Dedicated Right-Side Tactical Inspector** | Selecting any node populates a rich right-hand pane with prerequisites, stats, and action button | Keeps the graph canvas clean while delivering deep tactical detail | 5 | 4 | Fixed right-hand `320px+` Inspector panel separated from the interactive graph canvas | GoW rune tablet frame & 3D video preview loop | `[Observed]` |
| 2 | **Mastery Progress Bar** | Tracks progression toward full mastery payoff per skill/category | Leverages Goal-Gradient & Zeigarnik completion drive | 4 | 4 | Branch Mastery `X/9` bars + `Keystones: K/2` counter | GoW Bronze/Silver/Gold Mod Token popups | `[Documented]` |

- **Mode B Fit Score:** Impact `4×3` + Fit `5×3` + CostInv `4×2` + RiskInv `4×2` = **43 / 50**.
- **Transformations:**
  - *Abstract:* Combine the clean Tactical Inspector pane with live route-planning buttons (`Unlock Node` + `Unlock Full Path (N SP)`).
  - *Constrain:* Keep node descriptions concise text + tag pills inside `ScrollContainer` (no heavy per-node video streams, honoring 8 GB RAM / Intel Iris Plus floor).
- **Playtest Pass/Fail Question:** *Is the right-side Tactical Inspector readable at `1280×720` with zero clipped buttons or overlapping text?*
- **Cut Line:** Defer per-node animated preview clips; use crisp vector iconography + live build summary numbers.
- **Taros Mapping:** `SkillTreeConstellation` right-side `ScrollContainer` Tactical Inspector (`>= 320px` width) + Goal-Gradient Branch Mastery bars.

---

### 14. Clair Obscur: Expedition 33 / Persona 5 / Metaphor: ReFantazio
- **Sources:** Atlus UI craft analyses & Metaphor/Persona 5 Royal/Clair Obscur Archetype showcase documentation `[Documented]`; typographic framing & stylized menu transitions `[Observed]`.
- **Pillars:** *Editorial Craft*, *Archetype Lineage*, *Unmistakable Tone*.
- **Loops:** Core (`stylish turn/reactive parry`) · Session (`dungeon -> Archetype/Rank growth -> inherit synergy`) · Long (`Royal/Apex Archetype evolution`).

| # | Feature | What It Does | Why It Works | Impact | Distinct | Mechanism (Reusable) | Expression (Do NOT Copy) | Evidence |
|---|---|---|---|---:|---:|---|---|---|
| 1 | **Editorial Hierarchy & Tone-Matched Chrome** | Every button, badge, and divider reflects the world's fiction rather than generic UI chrome | Satisfies Aesthetic-Usability Effect and eliminates "UI slop" | 5 | 5 | Unified `TarosUITheme` palette (`#12141A`, `#C89B3C`, `#EAE0CC`, `#9E66FA`) + vector astrolabe accents | Persona 5 skewed red/black pop-art or Metaphor Renaissance parchment ink | `[Observed]` |
| 2 | **Archetype Lineage Synergy** | Progression links character rank/evolution directly to passive build identity | Unifies narrative rank with mechanical skill investment | 4 | 4 | Sequence `9 -> 0` synergy badge & resonance calculation inside Skill Tree | Metaphor Royal Archetype unlock trees | `[Documented]` |

- **Mode B Fit Score:** Impact `4×3` + Fit `4×3` + CostInv `3×2` + RiskInv `4×2` = **38 / 50**.
- **Transformations:**
  - *Re-theme:* Build Taros's own Victorian-occult astrolabe voice via `TarosUITheme` instead of Persona pop-art or generic glassmorphism.
  - *Constrain:* Keep `reduced_motion` strict: all decorative animations freeze cleanly without breaking clarity.
- **Playtest Pass/Fail Question:** *Does the Skill Tree screen unmistakably feel like Victorian-occult Legends of the Taros rather than a generic SaaS dashboard?*
- **Cut Line:** Avoid tilted/skewed text (`rotation != 0` on labels) which hurts readability at `1280×720`.
- **Taros Mapping:** `TarosUITheme` design tokens + Sequence `9 -> 0` Synergy summary in `SkillTreeConstellation` & `get_build_summary()`.

---

### 15. Monster Hunter World / Wilds
- **Sources:** Capcom Monster Hunter World / Wilds Skill Info & Equipment Details documentation `[Documented]`; aggregated active skill list UI `[Observed]`.
- **Pillars:** *Aggregated Transparency*, *Build Math*, *Preparation*.
- **Loops:** Core (`hunt / stagger / break parts`) · Session (`hunt -> forge/upgrade -> check total active skills`) · Long (`optimize endgame set synergies`).

| # | Feature | What It Does | Why It Works | Impact | Distinct | Mechanism (Reusable) | Expression (Do NOT Copy) | Evidence |
|---|---|---|---|---:|---:|---|---|---|
| 1 | **Live Aggregated Build Sheet** | Displays one consolidated readout of every active damage, defense, dodge, and utility multiplier | Players never have to sum 12 node tooltips in their head | 5 | 4 | `get_build_summary()` computes live totals (`melee_damage_mult`, `damage_reduction_bonus`, `obs_bonus_dodges`, etc.) | MH armor skill point bar blocks | `[Documented]` |
| 2 | **Searchable Skill Skill-Tag Index** | Filters build choices by combat role (`Guard`, `Evade`, `Speed`, etc.) | Speeds up build crafting for specific boss encounters | 4 | 4 | `get_node_tags()` + `search_nodes(query, branch)` | MH Decoration/Skill filter sub-menus | `[Observed]` |

- **Mode B Fit Score:** Impact `4×3` + Fit `4×3` + CostInv `4×2` + RiskInv `4×2` = **40 / 50**.
- **Transformations:**
  - *Abstract:* Distill MH's skill tally sheet into Taros's collapsible/live **Active Build Summary** drawer showing exact live stat outputs.
- **Playtest Pass/Fail Question:** *After unlocking `c_root`, `a_arm_power`, and `a_armor_mast`, can a player read their exact combined Melee Damage % and Bonus Max HP in the Live Build Summary?*
- **Cut Line:** Keep the Live Build Summary compact (key combat/mobility/resource stats only) so it doesn't push action buttons off-screen.
- **Taros Mapping:** `SkillTreeSystem.get_build_summary()` `"stats"` dictionary + Live Build Summary drawer in `SkillTreeConstellation`.

---

### 16. Salt & Sanctuary
- **Sources:** Ska Studios *Salt & Sanctuary* Tree of Skill wiki (`saltandsanctuary.wiki.fextralife.com`) `[Documented]`; dark atmospheric node web `[Observed]`.
- **Pillars:** *Interconnected Web*, *Atmospheric Weight*, *Route Discovery*.
- **Loops:** Core (`weighty 2D melee / roll`) · Session (`sanctuary -> level up -> place Black Pearl`) · Long (`traverse web toward Class 5 gear`).

| # | Feature | What It Does | Why It Works | Impact | Distinct | Mechanism (Reusable) | Expression (Do NOT Copy) | Evidence |
|---|---|---|---|---:|---:|---|---|---|
| 1 | **Inspect Any Distant Node Freely** | Players can inspect & plan toward far-away capstones without unlocking precursors first | Gives long-term narrative/build goals from minute one | 4 | 4 | Allow selecting & inspecting ANY locked node on the canvas + automatic route preview | Salt & Sanctuary monochrome web & Salt/Pearl icons | `[Observed]` |
| 2 | **Clear Connectedness Lines** | Bright active paths contrast crisply against dark fogged-out locked edges | Instant spatial reading of "where I am" vs "where I can go" | 3 | 4 | Distinct unlocked vs available vs planned vs locked Bezier styling | Salt & Sanctuary soot-gray texture | `[Inferred]` |

- **Mode B Fit Score:** Impact `3×3` + Fit `4×3` + CostInv `4×2` + RiskInv `4×2` = **37 / 50**.
- **Transformations:**
  - *Recombine:* Pair free distant inspection with `unlock_path_to()` so players can inspect a Keystone early AND auto-buy the path once they earn the SP.
- **Playtest Pass/Fail Question:** *Can a fresh player at Level 1 select a locked Tier-4 Keystone (`a_key_sovereign`) and inspect its full stats and prerequisite chain?*
- **Cut Line:** Avoid opaque fog-of-war hiding distant node names; all 45 nodes are inspectable anytime for strategic planning.
- **Taros Mapping:** Unconditional node selection in `SkillTreeConstellation` + `get_unlock_path()` route highlighting.

---

### 17. Grim Dawn (Devotion Constellations)
- **Sources:** Crate Entertainment *Grim Dawn* Devotion Guide (`grimdawn.com/guide/character/devotion`) `[Documented]`; Devotion constellation star-map & search bar UI `[Observed]`.
- **Pillars:** *Constellation Identity*, *Celestial Completion*, *Build Search*.
- **Loops:** Core (`ARPG proc triggers on attack`) · Session (`restore shrine -> Devotion Point -> complete constellation`) · Long (`tier-3 celestial constellations`).

| # | Feature | What It Does | Why It Works | Impact | Distinct | Mechanism (Reusable) | Expression (Do NOT Copy) | Evidence |
|---|---|---|---|---:|---:|---|---|---|
| 1 | **Illuminating Constellation Emblems** | Completing every star in a constellation illuminates the background celestial emblem artwork | Unmatched Peak-End & Goal-Gradient satisfaction | 5 | 5 | Draw crisp geometric branch emblem behind each sector; illuminate in `#C89B3C`/`#9E66FA` when `9/9` mastered | Grim Dawn painted zodiac deities & Affinity colored stars | `[Documented]` |
| 2 | **Live Search Highlighting Across Constellations** | Typing a keyword highlights matching constellations/nodes across the entire starfield | Lets players treat 55 constellations like an instant build oracle | 5 | 4 | Real-time search bar + tag chips pulsing matching nodes across all 5 radial branches | Grim Dawn top search box & glowing yellow star ring | `[Observed]` |

- **Mode B Fit Score:** Impact `5×3` + Fit `5×3` + CostInv `4×2` + RiskInv `5×2` = **48 / 50**.
- **Transformations:**
  - *Abstract:* Replace Grim Dawn's complex 5-color Affinity point prerequisites (which cause frequent backtracking math) with Taros's direct topological prerequisites (`requires`) + `9/9` branch completion illumination.
  - *Re-theme:* Procedural geometric astral crests (Shield/Crest, Twin Hook, Compass Gate, Spell Matrix, Radiant Crown) drawn cleanly in `_ConstellationCanvas._draw()`.
- **Playtest Pass/Fail Question:** *When a player unlocks the 9th node in any branch, does the sector's astral emblem visibly illuminate with brass-violet radiance and a `MASTERED` status?*
- **Cut Line:** Keep branch emblems crisp procedural vector geometry in `_draw()` (zero external raster image dependencies or load hitching).
- **Taros Mapping:** `SkillTreeConstellation` procedural sector emblem illumination on `mastered == true` + `search_nodes()`.

---

### 18. Assassin's Creed Valhalla
- **Sources:** Ubisoft Assassin's Creed Valhalla Skills & Power Level documentation `[Documented]`; Raven/Wolf/Bear radial constellation UI `[Observed]`.
- **Pillars:** *Radial Tri-Pillar*, *Color-Blind Safety*, *Macro Orientation*.
- **Loops:** Core (`melee / bow / stealth`) · Session (`2 skill points -> expand constellation branch`) · Long (`converge across outer mastery clusters`).

| # | Feature | What It Does | Why It Works | Impact | Distinct | Mechanism (Reusable) | Expression (Do NOT Copy) | Evidence |
|---|---|---|---|---:|---:|---|---|---|
| 1 | **Color-Sector + Glyph Dual Encoding** | Combines sector orientation, node shape, and crisp icons instead of relying purely on hue | Protects deuteranopia/protanopia accessibility across dense graphs | 4 | 4 | Never encode state/branch by color alone: add dashed vs solid conduits, padlock/check/star glyphs, and tier shapes | AC Valhalla Raven/Bear/Wolf animal reliefs & 400+ power grid | `[Observed]` |
| 2 | **Directional Radial Clustering** | Branches radiate outward from a shared origin along clean angular lanes | Gives an instant spatial compass (`North = Combat`, etc.) | 3 | 4 | `5 × 72°` radial sector geometry around `(0, 0)` | AC Valhalla fog clouds hiding unvisited nodes | `[Observed]` |

- **Mode B Fit Score:** Impact `3×3` + Fit `4×3` + CostInv `4×2` + RiskInv `4×2` = **37 / 50**.
- **Transformations:**
  - *Constrain:* Reject Valhalla's `400+` micro-stat bloat (`+1.5 Melee Damage`) in favor of `45` high-impact Taros nodes, keeping only the crisp radial orientation and color-blind safe visual encoding.
- **Playtest Pass/Fail Question:** *Can a player distinguish Locked, Available, Planned Route, and Unlocked conduits and nodes with zero color clues (purely via dash pattern, width, shape, and glyph)?*
- **Cut Line:** Never obscure unvisited nodes under opaque fog; always show the entire 45-node silhouette clearly.
- **Taros Mapping:** Multi-encoded Bezier edge styles + padlock/check/star vector glyphs in `SkillTreeConstellation`.

---

### 19. Baldur's Gate 3 / Dragon Age
- **Sources:** Larian Studios Baldur's Gate 3 Feats & Class Progression documentation (`bg3.wiki`) & Dragon Age Veilguard skill-tree UI breakdowns `[Documented]`.
- **Pillars:** *Roleplay & Utility*, *Character Identity*, *Readable Cards*.
- **Loops:** Core (`tactical encounter / dialogue check`) · Session (`level up -> choose feat/specialization`) · Long (`archetype culmination`).

| # | Feature | What It Does | Why It Works | Impact | Distinct | Mechanism (Reusable) | Expression (Do NOT Copy) | Evidence |
|---|---|---|---|---:|---:|---|---|---|
| 1 | **Utility & Social Nodes Alongside Combat** | Economy, dialogue/merchant discounts, and world traversal share the tree with combat | Rewards non-combat exploration and roleplay fantasies | 4 | 4 | Include `w_root`, `w_compass`, `w_recall`, `a_diplomat`, `w_key_omni` with `Economy`/`Utility` tags | BG3 D&D 5e Feat rules & Dragon Age hex web | `[Documented]` |
| 2 | **Readable Card Typography & Archetype Labels** | High-contrast serif/sans typography + clear archetype titles anchor build identity | Eliminates eyestrain on stat-dense RPG screens | 4 | 4 | `TarosUITheme` typography hierarchy + `archetype_title` badge in Build Summary | BG3 gold filigree frames | `[Observed]` |

- **Mode B Fit Score:** Impact `4×3` + Fit `4×3` + CostInv `4×2` + RiskInv `4×2` = **38 / 50**.
- **Transformations:**
  - *Recombine:* Surface exploration/economy modifiers (`Exploration Gold/XP`, `Merchant Discount`) right alongside combat stats inside `get_build_summary()`.
- **Playtest Pass/Fail Question:** *Do exploration & economy builds (`Waypoint` + `Silver-Tongue Envoy`) feel explicitly represented in `search_nodes("Economy")` and the Build Summary?*
- **Cut Line:** Avoid sub-menu modal popups for individual choices; keep everything inline inside the Inspector.
- **Taros Mapping:** `"Economy"` / `"Utility"` / `"Heal"` node tags + `TarosUITheme` contrast tokens + `archetype_title`.

---

### 20. Nioh 2
- **Sources:** Team NINJA Nioh 2 Skill Trees & Shiftling/Samurai guides `[Documented]`; radial multi-node skill ring UI `[Observed]`.
- **Pillars:** *Resource Flow*, *Stance Tempo*, *Active Skill Customization*.
- **Loops:** Core (`combo -> Ki Pulse -> stance swap / dodge`) · Session (`Amrita/proficiency -> Skill Point -> refine combat flow`) · Long (`mystic art mastery`).

| # | Feature | What It Does | Why It Works | Impact | Distinct | Mechanism (Reusable) | Expression (Do NOT Copy) | Evidence |
|---|---|---|---|---:|---:|---|---|---|
| 1 | **Stamina/Spirit Tempo Recovery Nodes** | Nodes reward offensive/defensive precision with instant resource refunds (`p_siphon`, `c_dodge`) | Links skill execution directly to resource sustainability | 4 | 5 | Highlight resource/cooldown-loop nodes via `Spirit/Weave`, `Cooldown`, `Stamina` tags | Nioh 2 Ki Pulse & Yokai Shift concentric wheels | `[Documented]` |
| 2 | **Active Skill Modification Clarity** | Clearly indicates which active button slot (`[Z]`, `[X]`, `[C]`, `[G]`) receives a new effect | Removes ambiguity over where an unlocked skill fires | 4 | 4 | Explicit `[Z]`, `[X]`, `[C]`, `[G]`, `[F]`, `[Q]`, `[V]` key badges in node details | Nioh 2 Samurai/Shiftling dual-ring icons | `[Observed]` |

- **Mode B Fit Score:** Impact `4×3` + Fit `4×3` + CostInv `4×2` + RiskInv `4×2` = **40 / 50**.
- **Transformations:**
  - *Abstract:* Group flow/tempo mechanics under clear searchable tags (`Cooldown`, `Stamina`, `Spirit/Weave`) without adding Nioh's extra per-skill customization sub-screens.
- **Playtest Pass/Fail Question:** *Can players building around rapid skill cycling search `"Cooldown"` or click `Spirit/Weave` and see every flow node immediately?*
- **Cut Line:** Keep `[Z/X/C]` slot bindings deterministic per branch rather than adding an extra skill-slot assignment sub-modal.
- **Taros Mapping:** `p_overload`, `p_siphon`, `c_brawler`, `c_dodge`, `c_key_duelist`, `w_blink_cd` tagged & surfaced in Inspector.

---

## 3. The 21 Laws of UX (`lawsofux.com`) Applied to Taros UI/UX

| # | Law of UX | Core Principle | Concrete Taros Implementation (`TarosUITheme`, `SkillTreeConstellation`, `CoreLoopHUD`, `Item3DViewportCard`) |
|---:|---|---|---|
| 1 | **Fitts's Law** | Time to acquire a target depends on distance and size | Every interactive button, branch pill, tag chip, zoom button, and close button enforces `MIN_TARGET_PX := 44` (`>= 44×44 px`); primary CTAs (`Unlock Node`, `Unlock Full Path`) sit prominently inside the right-hand Inspector. |
| 2 | **Hick's Law** | Decision time rises logarithmically with choice count | `5` distinct pillars (`9` nodes each) instead of a 500-node soup; `6` single-click tactical tag chips; branch focus pills isolate one 9-node sector on demand. |
| 3 | **Jakob's Law** | Users prefer familiar interaction patterns | Standard RPG constellation pan/zoom/click, `/` search shortcut, `Esc` close, `L1`/`R1` bumper branch tabs, and D-pad/Arrow directional selection. |
| 4 | **Miller's Law** | Working memory holds `7 ± 2` chunks | Exactly `9` nodes per branch (`1` Root -> `2` Forks -> `4` Tier-3 -> `2` Keystones); `CoreLoopHUD` displays 1 current stage title, 1 objective, 1 hint, and 1 progress bar. |
| 5 | **Postel's Law** | Be liberal in what inputs you accept, strict in safety/output | Accept click, hover, wheel, drag, Arrow keys, `WASD`, D-pad, `L1`/`R1`, `Enter`/`Space`, and tag/text aliases in `search_nodes()`; guard `unlock_path_to()` atomically so partial/corrupt spends never happen. |
| 6 | **Peak-End Rule** | Users judge experiences by emotional peaks and endings | Unlocking all `9/9` nodes illuminates the branch's astral emblem in brass-violet (`MASTERED`); `unlock_path_to()` fires a clean summary message and glows the entire chain. |
| 7 | **Aesthetic-Usability Effect** | Cohesive craft increases perceived usability & trust | `TarosUITheme` Victorian-occult palette (`#12141A`, `#1B1F2A`, `#C89B3C`, `#EAE0CC`, `#9E66FA`) + `Item3DViewportCard` 3-point chiaroscuro lighting + smooth cubic Bezier curves. |
| 8 | **Von Restorff Effect** | Distinctive items stand out in memory | Tier-4 Keystones use oversized 8-pointed stars + brass-violet halos; primary CTAs (`Unlock Node`, `Unlock Full Path`) use solid `#C89B3C` Brass over `#12141A` text. |
| 9 | **Tesler's Law** | Inherent complexity cannot be vanished, only shifted | Path calculation complexity is absorbed by `SkillTreeSystem.get_unlock_path()` + `unlock_path_to()` instead of forcing players to click 5 prerequisites manually. |
| 10 | **Doherty Threshold** | Interaction feels instantaneous below `400 ms` | Hovering/selecting any node recomputes `get_unlock_path()` and redraws the canvas on the next frame (`< 16 ms`); search & tag filters update immediately without blocking threads. |
| 11 | **Zeigarnik Effect** | Incomplete tasks stay mentally active | Locked Tier-4 Keystones stay visible across the wheel with exact `Route: N SP` badges and branch progress counters (`3/9`, `Keystones: 0/2`). |
| 12 | **Goal-Gradient Effect** | Effort accelerates closer to a visible goal | 5 dedicated Branch Mastery `ProgressBar` meters (`X/9`) + illuminating sector emblem reward pushing a branch to `9/9`. |
| 13 | **Parkinson's Law** | Task expands if not bounded | `15g` leaf undo + 2-click inline `Full Respec` keep build experiments quick (< 3 seconds) without modal friction. |
| 14 | **Serial Position Effect** | First and last items are remembered best | Toolbar places `All` + Branch pills first and `SP` / `Close` cleanly anchored; Inspector places Node Title + Action CTAs at top and Build Summary at bottom. |
| 15 | **Choice Overload** | Too many unorganized options paralyze choice | Search box + `6` tactical tag chips + branch focus immediately narrow 45 nodes down to 3–9 relevant targets. |
| 16 | **Cognitive Load** | Minimize extraneous visual & mental parsing | Non-matching nodes dim smoothly during search; `CoreLoopHUD` keeps stage instructions concise (`<= 3` upgrade buttons when in `UPGRADE` stage). |
| 17 | **Pareto Principle** | `~20%` of controls drive `~80%` of usage | Branch pills, Search, Canvas click/focus, `Unlock Node`, and `Unlock Full Path` occupy primary screen priority; Respec and full stats sit neatly below. |
| 18 | **Law of Proximity** | Close elements are perceived as grouped | Each branch's 9 nodes sit inside its own `72°` radial wedge; action buttons sit directly beneath node prerequisites; Live Build stats sit inside one dedicated drawer. |
| 19 | **Law of Prägnanz** | People interpret complex forms in the simplest shape | Pure geometric node silhouettes (`Octagon`, `Circle`, `Diamond`, `8-Pt Star`) and simple astrolabe sector crests read faster than noisy bitmaps. |
| 20 | **Law of Similarity** | Shared visual properties signal shared function | Consistent tier shapes across all 5 branches; consistent `#C89B3C` brass for available/unlocked, `#9E66FA` violet for arcane/route pulses, `#8B2635` blood iron for destructive respec. |
| 21 | **Law of Uniform Connectedness & Common Region** | Enclosures and connecting lines unify related items | Cubic Bezier conduits explicitly trace prerequisite flow; `PanelContainer` common regions (`#1B1F2A` + `1px #C89B3C` hairline) frame Toolbar, Canvas, Inspector, Mastery, and Build Summary cleanly. |

---

## 4. Exact Taros Constellation Topology & API Blueprint

### 4.1 5-Sector Radial Coordinates (`SkillTreeConstellation`)
Each branch occupies a `72°` (`2*PI / 5`) sector starting at `-90°` (`-PI / 2`, 12 o'clock) clockwise:
- **Sector 0 (`combat`, `-90°`):** `c_root` -> (`c_heavy`, `c_brawler`) -> (`c_breaker`, `c_slam`, `c_parry`, `c_dodge`) -> (`c_key_titan`, `c_key_duelist`)
- **Sector 1 (`grapple`, `-18°`):** `g_root` -> (`g_zip`, `g_glide`) -> (`g_cyclone`, `g_snare`, `g_reach`, `g_wall`) -> (`g_key_reaper`, `g_key_wind`)
- **Sector 2 (`waypoint`, `+54°`):** `w_root` -> (`w_blink`, `w_anchor`) -> (`w_blink_cd`, `w_blink_dmg`, `w_compass`, `w_recall`) -> (`w_key_void`, `w_key_omni`)
- **Sector 3 (`arcane`, `+126°`):** `p_root` -> (`p_distort`, `p_weave`) -> (`p_domain`, `p_overload`, `p_siphon`, `p_alchemy`) -> (`p_key_cataclysm`, `p_key_archon`)
- **Sector 4 (`aura`, `+198°`):** `a_root` -> (`a_arm_power`, `a_obs_sense`) -> (`a_arm_break`, `a_armor_mast`, `a_blood_cd`, `a_diplomat`) -> (`a_key_sovereign`, `a_key_sage`)

**Radial Rings & Angular Spread:**
- **Tier 1 (`R = 135`):** `0°` offset (`Octagon`)
- **Tier 2 (`R = 240`):** `±16°` offset (`Circle`)
- **Tier 3 (`R = 365`):** `-24°, -8°, +8°, +24°` offsets (`Diamond`, minimum neighbor clearance `> 101` logical units)
- **Tier 4 Keystones (`R = 485`):** `±16°` offset (`8-Point Star`, converging from left/right Tier-3 pairs)

### 4.2 `SkillTreeSystem` Top-20 API Contract
All 7 APIs preserve every existing constant (`NODES`, `BRANCH_ORDER`, `BRANCH_TITLES`, `LEAF_REFUND_GOLD = 15`, `FULL_RESPEC_GOLD = 50`) and method signature:
1. `get_unlock_path(target_node_id: String) -> Array[String]` — topological post-order missing prerequisite chain ending with `target_node_id`; `[]` if unknown or already unlocked.
2. `get_unlock_path_cost(target_node_id: String) -> int` — exact SP sum across `get_unlock_path(target_node_id)`.
3. `unlock_path_to(target_node_id: String, progression: ProgressionSystem = null) -> Dictionary` — atomic path purchase with full SP validation, single `sync_progression_bonuses(progression, true)`, and signal emission (`skill_event`, `skill_tree_changed`).
4. `get_node_tags(node_id: String) -> Array[String]` — curated tactical tags (`Combat`, `Grapple`, `Waypoint`, `Arcane`, `Aura`, `Root`, `Notable`, `Keystone`, `Active Skill`, `Crit/Parry`, `Dodge`, `Guard Break`, `Torpor`, `Grapple/Glide`, `Spirit/Weave`, `Aura/Defense`, `Speed`, `Cooldown`, `Economy`, `Heal`, `Stamina`, `Blink`).
5. `search_nodes(query: String, branch_filter: String = "") -> Array[String]` — multi-token case-insensitive matching across node ID, name, description, branch title, and `get_node_tags()`.
6. `get_branch_mastery_progress(branch: String) -> Dictionary` — `{branch, title, unlocked, total, ratio, keystones_unlocked, keystones_total, mastered}`.
7. `get_build_summary(progression: ProgressionSystem = null) -> Dictionary` — `{unlocked_count, total_nodes, skill_points, dominant_branch, archetype_title, active_keystones, active_keystone_names, branch_progress, stats, sequence_synergy, sequence_summary}`.

### 4.3 Mode B Cut Lines & Verification Gates
- **Playtest Gate 1 (5-Second Rule):** New player identifies `SP`, clicks any locked Tier-4 Keystone, reads `Route: N SP`, and unlocks or filters within 5 seconds.
- **Playtest Gate 2 (Colorless / Reduced-Motion Parity):** Grayscale + `reduced_motion = true` + `high_contrast_hud = true` preserve 100% of state differentiation (`Octagon/Circle/Diamond/Star`, dashed vs solid edges, padlock/check/star glyphs) and `>= 4.5:1` contrast (`#9B9280` on `#12141A` = `5.98:1`, `#EAE0CC` on `#1B1F2A` = `12.56:1`).
- **Cut Line:** If playtesting reveals controller focus confusion between the top toolbar and canvas, auto-focus the selected node when switching branches via `[L1]`/`[R1]` and bind `Esc` cleanly to `close_requested`.
