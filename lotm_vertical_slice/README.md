# Legends of the Taros: The Day Has Come (*Legends of the Taros I*)

Original Victorian-occult 3D Action-RPG vertical slice featuring dynamic 3-hit melee combos, telegraphed parries, Perfect Dodge i-frames, spell-weaving, Arcane Guard Shields, and Boss AoE danger rings — optimized for Intel MacBooks (Iris Plus / 8GB–16GB RAM / HDD-safe), dedicated GPUs, plug-and-play controllers, and mobile cross-play.

> **Standalone Guides:** [HOW_TO_INSTALL.md](HOW_TO_INSTALL.md) (Windows, macOS & Top-10 Gaming Linux Distros) · [HOW_TO_PLAY.md](HOW_TO_PLAY.md) (Controls, 30 Paths, Forging, Aura & Skill Tree) · [WIKI_COMMANDS.md](WIKI_COMMANDS.md) (All Console & Compass Commands)

## How to Run (macOS / Windows)
1. Open **Godot 4.3+** (Standard edition).
2. Click **Import** → select `lotm_vertical_slice/project.godot`.
3. Press **Play (`F5`)**.
4. Customize your character live in 3D on the **Starter Menu** (14 Face Presets, 10 Facial Features/Piercings, 14 Eye Colors, 14 Melanin Skin Tones, 12 Hairstyles, 12 Hair Colors, 8 Builds, 10 Outfit Palettes, 8 Headgear, Tribal Identity, Line of Work, and Bloodline Race), then click **ENTER WORLD**.

## Dynamic Fighting, Acquisition & Controls
- **Production Systems:** Host-authoritative multiplayer state/actions, secure room-code joins, atomic save migrations/backups, terrain LOD budgets, deterministic balance checks, accessibility controls, and opt-in diagnostics are included.
- **Polished First 30-Minute Core Loop:** A guided first session moves from the nearest Unknown Pathway Shrine to a first weapon, three attack-training hits, a tuned Trial Mossback encounter, and a permanent choice between Vanguard, Grapple, or Arcane progression.
- **Dynamic Combat Mechanics:**
  - **3-Hit Melee Combo (`LMB` / `R2`):** Slash I (`1.0×`) → Cleave II (`1.25×`) → **Heavy Finisher III** (`1.70×` + shatters enemy Arcane Guard Shields!).
  - **Weapon-Specific Articulation:** Every weapon has its own wind-up, strike arc, recovery, stance, reach, and weapon proportions; blades, polearms, blunt weapons, firearms, bows, arcane implements, gauntlets, and claws do not share a single generic swing.
  - **Organic Character & Creature Motion:** Shoulder, hip, head, torso, and weapon joints blend idle, walk, attack, recoil, and recovery poses. Creature gaits and attack follow-through vary by archetype.
  - **Telegraphed Windups & Critical Parry (`F` / `Y` / `Triangle`):** Enemies glow golden and display `[!] PARRY / DODGE` before striking — Critical Parry shatters their shield, reflects damage, and leaves them **Stunned & Vulnerable (+50% dmg)**.
  - **Live Target Intel:** Lock onto an enemy with `[L]` / Middle Mouse to see its health, shield, torpor, tier, and boss phase in a dedicated encounter panel.
  - **Boss Phase II:** Alpha and Boss creatures become enraged at 50% HP, gaining faster movement, stronger attacks, quicker AoE telegraphs, and a shorter slam cooldown.
  - **Perfect Dodge Roll (`Q` / `R3`):** Directional roll with `0.35s` i-frames (costs 18 Stamina). Dodging an incoming strike restores +25 Stamina and boosts your next counter by +35%!
  - **Spell-Weaving:** Casting `Z`/`X`/`C` right after a melee hit deals **+30% Spell-Weave Bonus** & heavy shield break.
  - **Target Lock-On (`Middle-Click` / `L`):** Smoothly locks onto the nearest enemy for circling & dodging Boss AoE slam rings.
- **Spawn Unawakened:** You start with only **Slot `[1]` Combat** and **no Arcane Path**.
  - Explore the map (follow the Compass Shrine hint) to find glowing **Unknown Pathway Shrines** and press **`E`** (`Square`/`X`) to randomly awaken 1 of 30 original Arcane Paths (Sequence 9, unlocks Slot `[4]`).
  - Walk up to the **Merchant Shop** or **Realistic Forge** and press **`E`** to acquire Weapons (`[2]`) and Grappling Hooks (`[3]`).
  - Defeat monsters & bosses for rare **Race Gems** (spend 3 Gems in `[Tab]` to reroll your bloodline).
- **Hotbar (1 active tool at a time):** **`1` / `2` / `3` / `4`** or **Mouse Wheel** (`L1`/`R1` on controller)
- **Combat & Movement:**
  - **`WASD`** — Move · **`Shift`** — Sprint · **`Ctrl`** — Crouch · **`Space`** — Jump (`Ctrl+Space` = Bullet Jump) · **`Q`** — Quick-Dash
  - **`LMB`** — Attack / Shoot / Fire Grappling Hook (when Slot `[3]` is selected)
  - **`Hold RMB`** — Over-the-Shoulder Aim (ADS) + Aim-Glide / Wall-Latch in mid-air
  - **`Z` / `X` / `C`** — Mastery Skills · **`V`** — Bloodline Ability · **`F`** — Semi & Critical Parry
- **World, Storyline, Free Roam & Menus:**
  - **`E`** (`Square`/`X`) — **Interact** (Voiced NPCs, Ships, Steam-Cars, Astral Waygates, Shrines, Forge, Ritual Cauldron, Merchant Shop)
  - **`J`** — **Story Journal**: 80 Main Quests (**Act I: 40** before Tinkertown → **Act II: 40** in Tinkertown), 20 optional Side Quests, Race Favorability and 140 Achievements. The journal shows **>> CURRENT QUEST** with a live objective counter (e.g. `Defeat Thorn Raptor x1 (0/1)`).
    - Quests complete automatically when you do the objective (talk, travel, defeat, forge, parry, etc.); every quest unlocks its own achievement.
    - **Soft gate:** free roam is always open, but Act II quests only start counting after all 40 Act I quests are done. Side quests never block progression.
  - **`Space` / `Enter`** (`Cross`/`A`) — Advance or skip voiced cutscene & NPC typewriter subtitles (uses Godot 4.3+ OS TTS voices; if no voice is installed the game tells you how to add one)
  - **Race Favorability & Neutral Banner:** Each playthrough randomly rolls regional standing (`-35` to `+35`) for every race, dynamically shifting trade prices and NPC reactions. Buy and raise/lower the **Neutral Banner (45g)** at Merchant Amara's shop to lock standing to Neutral (`1.0×` fair trade).
  - **Free Roam Vehicles & 3-Layer Teleportation:** Board **Ships** at the East/West Harbors or **Steam-Cars** on the roads (`E`), **Astral Blink (`G`)** when Awakened, drop up to 2 **Personal Astral Anchors (`U`)**, and Fast Travel between discovered **Astral Waygates** in **`M`**.
  - **`Tab`** — Stats, Rare Race Gem Reroll, Owned Gear Switcher & Quick Actions · **`M`** — Map, Waygate Fast Travel, Online Cross-Play, Save & Load · **`T`** — Torch · **`P`** — 3D Ping · **`Esc`** — Close Menu
  - **`N`** — Skill Tree (5 branches, undo/respec) · **`H`** — Armament Aura · **`K`** — Observation Aura · **`F5`** — Cycle camera views · **`O`** — Settings & Keybind guide · **`/`** — Command console (see [WIKI_COMMANDS.md](WIKI_COMMANDS.md))

## Saving & Continue
- **Autosave:** after every completed quest (at most once every 20 s) to `user://taros_autosave.zstd`.
- **Manual save:** `M` → **Save**, `Tab` → Quick Actions → **Save**, or `/save`. Stored in `user://legends_of_taros_save.zstd`.
- **Continue:** the Starter Menu's **CONTINUE** button (or `/load`) loads the most recent of the two slots. `/load manual` or `/load auto` picks a specific one.
- **Saved state:** level, stats, gold, gems, weapons/hooks/armor and materials, active hotbar slot, quests, achievements, skill tree points and unlocked nodes, Armament/Observation aura stages, discovered Astral Waygates, personal anchors, world time & discovered regions, cosmetic appearance, bloodline race, position, and duel wins.

## Automatic Controller & Touch Support (PS5 DualSense · Xbox · Mobile)
Plug in via USB or pair via Bluetooth — works automatically:
- **Left / Right Stick** — Move & Camera · **L3** — Sprint · **R3** — Quick-Dash
- **Cross / A** — Jump (`Circle/B + Cross/A` = Bullet Jump) / Advance Dialogue · **Circle / B** — Crouch / Close Menu
- **R2 / RT** — Attack / Shoot / Grapple · **L2 / LT** — Aim (ADS) & Aim-Glide
- **L1 / LB & R1 / RB** — Cycle Hotbar (`1`–`4`) · **Square / X** — **Interact** · **Triangle / Y** — Parry
- **D-Pad Left / Up / Right / Down** — Skills `Z` / `X` / `C` / Bloodline `V` · **Options/Start** — Stats · **Share/Back** — Map
- **Quick Actions (controller):** press **Options/Start**, then use the D-pad and **Cross/A** on **Journal**, **Skill Tree**, **Settings**, **Torch**, **Ping** or **Save**.
- **Mobile Touch Overlay:** automatic virtual controls including **Interact**, **Swing**, **Jump**, **Strike**, **Parry**, and **Map/Ping**.

## Developer Checks
- Inside `lotm_vertical_slice/`: `godot --headless --import`, then `godot --headless -s res://tests/run_tests.gd`. Covers quest counts, achievement/trigger coverage, a full campaign simulation, the soft gate, derived stat pool recalculation & respec anti-exploit, all 45 skill tree nodes across 5 branches, 30 creatures & 10 races catalog checks, and full save/load round-trips.
- GitHub Actions runs the same checks plus an originality scan: [godot-check.yml](../.github/workflows/godot-check.yml).
- See [CHANGELOG.md](CHANGELOG.md) for recent fixes.

See [LEGAL_AND_ATTRIBUTION.md](LEGAL_AND_ATTRIBUTION.md) for IP and privacy details.
