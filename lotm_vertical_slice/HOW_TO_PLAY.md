# How to Play — Legends of the Taros: The Day Has Come

> **Standalone Player's Handbook (`v1.7.1`)** covering your First 10 Minutes, **100-HP Starting Balance**, Verified Collision-Free Controls & Remappable Controller Settings, Combat, 30 Original Arcane Paths, Realistic Forging, Aura (Armament & Observation), the 45-Node Skill Tree, 34 Creatures + 4 Shiny! Variants + 3 Bosses, 100 Quests & 140 Achievements, Fast Travel, Survival, Sandbox/Compass Commands, and Phase 2 / Wave 2 / Omni-Surface PBR Systems.
>
> Need standalone `.exe`, `.dmg`, or Linux installation instructions? See [HOW_TO_INSTALL.md](HOW_TO_INSTALL.md).
> Need every slash command and compass route? See [WIKI_COMMANDS.md](lotm_vertical_slice/WIKI_COMMANDS.md).

---

## 1. Your First 10 Minutes (Quick Start Loop)

### The Guided First 30-Minute Core Loop
After **ENTER WORLD**, the on-screen Core Loop panel guides one complete first-session arc:
1. **Awaken:** Reach the nearest Unknown Pathway Shrine and press `[E]`.
2. **Equip:** Buy or forge your first weapon in Slot `[2]`.
3. **Practice:** Land 3 attacks on the Trial Mossback.
4. **Confront:** Defeat the Trial Mossback using movement, dodging, and the 3-hit combo.
5. **Choose:** Permanently unlock the first node in **Vanguard**, **Grapple**, or **Arcane** and receive a completion reward.

The objective panel remains visible throughout this opening sequence and saves its progress with your world.

1. **Create Your Explorer (Starter Menu — `100` Base HP & World Seed):**
   Every Level 1 adventurer starts around a **100 Max HP baseline** (`+5 HP` per level, `+1 HP` per Strength, `+0.5 HP` per Stamina). Pick a custom **World Seed** or click **Random Seed** to generate a deterministic or brand-new procedural realm, then choose from **26 adult character variants** (`18` Quaternius CC0 + `8` Vault Models CC-BY 4.0), Cultural Identity (8 starting cultural attire styles & random name pools), Line of Work (`27` professions / `6` starting jobs), appearance (14 faces, 14 skin tones, 12 hairstyles, 14 eye colors, 10 facial features, 8 body builds, 10 coat palettes, 8 starter headgears), and Bloodline Race roll.
   *Note: The Starter Menu displays your race's **ancient bloodline lineage lore only** so exploration never spoils hidden stat attributes during character creation.*
2. **Awaken at an Unknown Pathway Shrine (`Act I #01`):**
   You enter Dawnlight Town Plaza as an **Unawakened Mortal**. Explore Dawnlight Plaza or the nearby wilderness to locate a pulsing **Mysterious Shrine** and press `[E]` (`Square` / `X`). Fate randomly seals one of **30 Original Arcane Paths** at **Sequence 9**!
3. **Claim Your First Weapon & Torch (`Act I #02–#03`):**
   Visit **Forgemaster Kaelen** at the Realistic Forge (`-8, 0.6, -6`) or **Merchant Amara** (`11, 1.2, 6`) to forge or buy your first weapon (Melee, Firearm, Crossbow, Gauntlet, or Fighting Claw). Toggle your handheld torch with **`[B]`** (or `/torch`) after dusk.
4. **Learn Your Combat Loop & Aura:**
   - Practice `[Q]` Perfect Dodges (`0.35s` i-frames) and `[F]` Critical Parries during golden `[!]` enemy attack telegraph rings.
   - Save `75g` for **Master Kenji** (`x=34, z=18`) to awaken **Armament Aura `[H]`**, and `100g` for **Seer Kora** (`x=-28, z=-34` on Whisperwoods Ridge) to awaken **Observation Aura `[Shift+H]`**.
5. **Spend Skill Points (`[N]` / `[K]`) & Prepare for Tinkertown:**
   As you clear the **40 Act I Main Quests** across Dawnlight Town, Emerald Whisperwoods, Sunscorch Desert, and Frostpeak Tundra, the **Act II Clockwork storyline** unlocks inside **Tinkertown Clockwork District**—though free roam across all 11 biomes is open from minute one!

---

## 2. Controls, Escape Pause & Settings Page (`[Esc]` / `[O]`) & Three Camera Perspectives

### Accessibility & Feedback
- **High Contrast HUD:** Enable or disable high-contrast labels in `[Esc]` -> Settings -> General.
- **Colorblind Modes:** Preset colorblind palettes and readable compass outlines inside Settings.
- **Combat Readability:** Toggle combat cues independently from other HUD elements.
- **Camera Shake:** Disable camera shake while retaining hit-stop and impact feedback.
- **Captions:** Adjust subtitle/caption text from 14px to 24px.
- **Opt-In Diagnostics:** Local diagnostic logs are disabled by default and only write to `user://taros_diagnostics.log` when enabled.

### Pause & Settings Page (`[Esc]` / `[O]`)
Press **`Esc`** during gameplay (or **`O`**, click the top-left **`[Esc] Menu / Settings`** HUD button, or choose **`Settings...`** on the Starter Menu) to open the **6-Tab Pause & Settings Page**:
- **General:** Graphics/Power Presets, Camera Mode (`[F5]`), **Camera Distance (`2.4–8.0m`)**, Mouse/Controller Sensitivity, Invert Y, FOV, **Shift-Lock Switch (`Left Alt`)**, Camera Head-Bob, **Reduced Motion**, HUD visibility toggles (*Minimap*, *Controls Legend*, *Crosshair*, **Live Performance Stats Overlay**), UI Scale (`85%–125%`), **Auto-Pause Solo Worlds**, Creative Mode, and **Reset All Settings**.
- **Video:** **Display Mode** (*Windowed / Borderless / Fullscreen*), **VSync** (*On / Off / Adaptive*), **FPS Limit** (*Auto / 30 / 60 / 90 / 120 / Unlimited*), **3D Render Resolution Scale (`50–100%` + macOS Retina HiDPI auto-scaling)**, **Brightness / Gamma**, Render Distance, Chunk Radius (`1–6`, default `2` / `5×5` for 8 GB Normal), Shadows, Particles, FX (*High-Res Effects / High / Balanced / Low Spark / Off*), and Atmospheric Fog.
- **Audio:** **Master Volume**, **Dialogue / Cutscene Voice Volume**, **Ambient Whisper Volume**, **Voice Speech Rate**, OS TTS Voices toggle, Ambient Whispers toggle, and Typewriter Subtitles toggle.
- **Controller:** Full plug-and-play gamepad remapping, presets, deadzones, response curves, trigger threshold, Aim Assist, and Vibration.
- **Session & Safety:** Live Room Code & World Seed copy, Disconnect Session, **Safe Chat / Profanity Filter**, **Streamer Privacy Mode** (hides room codes), **Multiplayer Join Policy** (*Everyone / Room Code Only / Solo Locked*), **Players in Realm Roster** (**Mute**, **Block**, host-only **Kick**), and local **Report Player / Issue** logging (`user://moderation_reports.log`). Remote joins require a secure `wss://` endpoint and the generated room code; direct plaintext hosting is limited to loopback development.
- **Controls:** Full keyboard, mouse, and gamepad reference.
- **Bottom Action Footer:** **Resume Game (`[Esc]`)**, **Save World**, **Reset Character** (2-click confirm), **Return to Title** (auto-saves), and **Quit Game**.

### Perspective Switching (`[F5]`)
Press **`F5`** (or use `/camera 1|2|3` in the console) to cycle cleanly through all three views:
1. **First-Person (`1st`):** Eye-level camera (`player avatar hidden`), crisp aiming & close immersion.
2. **Third-Person Back (`3rd Back` — Default):** Over-the-shoulder tactical combat camera with ADS zoom.
3. **Third-Person Front (`3rd Front`):** Mirrored selfie/front camera facing your character and armored silhouette.

### Industry-Standard Controller Settings (`[Esc]` / `[O]` -> Controller)
Open **`[Esc]` -> Controller** (or type `/controller status`) to configure every option modern console and PC games offer:
- **4 Layout Presets + Per-Action Remapping:** Choose *Default*, *Tactical* (Crouch on `R3`), *Bumper Jumper* (Jump on `LB`), or *Souls-like* (`B`/`Circle` Roll, `R3` Lock-On), or click any of the **17 gameplay actions** and press any controller button to rebind (duplicates swap automatically; `Start/Options` and `Back/Share` remain reserved for menus).
- **Look, Sensitivity & Deadzones:** Independent **Horizontal (`X`)**, **Vertical (`Y`)**, and **ADS** sensitivity (`0.25×`–`4.0×` / `1.5×`), independent **Invert X / Invert Y**, **Southpaw** stick swap, scaled radial **Inner Deadzones** (`0.10` Left / `0.08` Right) + **Outer Deadzone** (`0.95`), **Linear / Dynamic / Exponential** response curves, and **Trigger Threshold** (`0.30`).
- **Toggles, Assist & Feedback:** **Flip Bumpers & Triggers** (Aim/Attack on `LB`/`RB`), independent **Toggle / Hold** choices for Sprint, Crouch, and Aim, **Aim Assist** (*Off / Low / Standard / Strong* reticle slowdown + subtle ADS pull), **Vibration Intensity** (`0–100%` + **Test Vibration**), **Auto / Xbox / PlayStation / Nintendo** button glyphs, and **Reset Controller to Defaults**.

### Complete Laptop / Keyboard & Controller Matrix (Collision-Free `v1.7.1` Layout)

| Action | Laptop / Keyboard & Mouse | PS5 DualSense / Xbox / Switch Pro (Remappable in `[Esc]` / `[O]`) |
| :--- | :--- | :--- |
| **Move / Steer Ship, Steam-Car & Mount** | `W` `A` `S` `D` | Left Stick (swaps if **Southpaw** ON) |
| **Sprint / Turbo / Fast Fly** | Hold `Shift` | Press `L3` / `LS` *(Toggle or Hold)* |
| **Crouch / Descend / Bullet Jump** | `Ctrl` (`Ctrl` + `Space` = Bullet Jump) | `Circle` (PS) / `B` (Xbox) / `A` (Nintendo) *(Toggle or Hold)* |
| **Jump / Double-Tap Fly (Creative)** | `Space` | `Cross` (PS) / `A` (Xbox) / `B` (Nintendo) |
| **Camera Look / Shift-Lock Switch** | Mouse Move · `Left Alt` (Lock / Free Cursor) | Right Stick *(Dynamic/Linear/Exponential + X/Y Invert)* |
| **Primary Attack / Fire / Grapple / Sculpt & Place** | `Left Click` (LMB) | `R2` / `RT` / `ZR` *(or `R1`/`RB` with Flip Bumpers ON)* |
| **Over-the-Shoulder Aim (ADS) / Glide / Dismantle** | Hold `Right Click` (RMB) | `L2` / `LT` / `ZL` *(Hold or Toggle)* |
| **Handheld Torch** | `B` *(or `/torch`)* | Quick Actions -> Torch *(or bind in `[O]`)* |
| **Build & Terraform Mode / Cycle Tools** | `Shift+B` (Toggle) · `[` / `]` (Cycle Tools) | `/build` or Keyboard `[Shift+B]` |
| **Lift / Place Workstation · Combat Stance** | `R` (Lift) · `Y` (Place) · `Shift+R` (Stance) | Keyboard / Console |
| **Target Lock-On** | `Middle Click` or `L` | Automatic Aim Assist + bindable Lock-On (`R3` in Souls-like) |
| **Blox-Style Hotbar & Mystic Fruit Skills** | `1`–`4` or Wheel (`5`–`7` / `Shift+1/2/3` Fruit Skills) | `L1` / `LB` and `R1` / `RB` |
| **Mastery Skills (`Z` / `X` / `C`)** | `Z`, `X`, `Shift+C` | D-Pad `Left` / `Up` / `Right` |
| **Meditation / Bloodline Racial Ability** | `V` (Meditate) · `Shift+V` (Bloodline) | D-Pad `Down` |
| **Semi & Critical Parry** | `F` | `Triangle` (PS) / `Y` (Xbox) / `X` (Nintendo) |
| **Perfect Dodge Roll (i-frames)** | `Q` | Press `R3` / `RS` *(or `B`/`Circle` in Souls-like)* |
| **Interact (NPCs / Stations / Vehicles / Tame / Bed)** | `E` | `Square` (PS) / `X` (Xbox) / `Y` (Nintendo) |
| **Armament Aura / Observation Aura** | `H` (Armament) · `Shift+H` (Observation) | Back `Paddle 1` / `Paddle 2` *(or remap any button in `[Esc]`)* |
| **Astral Blink / Personal Anchor** | `G` (Blink) · `U` (Drop Anchor, max 2) | HUD / Command Console |
| **3D Ping / Spyglass / Finder / Camera View** | `P` (Ping) · `F4` or `.` (Spyglass) · `F6` (Finder) · `F5` (View) | Bindable in `[Esc]` / HUD / Console |
| **Radial Wheel / Stats / Workshop / Skill Tree** | `Tab` Wheel · `C` Stat Sheet · `I` Workshop · `N` or `K` Skill Tree | `Options/Start` (Stats & Quick Actions) |
| **Map / Journal / Settings / Chat / Console / Help** | `M` Map · `J` Journal · `O` / `Esc` Settings · `T` Chat · `/` Console · `F1` Help | `Share/Back` (Map) · `Circle/B` (Close) |

---

## 3. The Hotbar & Combat Mechanics

Every build revolves around switching cleanly across the 4-slot core bar (with slots `5`–`7` / `Shift+1/2/3` reserved for equipped Mystic Fruit skills):

- **Slot `[1]` Combat (Always Owned):** Unarmed Martial Combo — `[Z]` *Quick Flurry*, `[X]` *Impact Palm*, `[Shift+C]` *Ground Slam*.
- **Slot `[2]` Weapon (54 Weapons — Forge or Buy):** Swaps dynamically between Swords/Polearms, **Gauntlets (4)**, **Fighting Claws (4)**, **Firearms (10)**, **Bows (2)** & **Crossbows (3)**, and **Arcane Focuses (5)**—plus **23 Shields** (`40` Studio GLBs + `145` Manifest GLBs + `25+` CC0 weapons). `[Z]` *Precision Strike*, `[X]` *Piercing Surge*, `[Shift+C]` *Execution Art*.
- **Slot `[3]` Grappling Hook (5 Tiers):** Fire with LMB to zip toward cliffs, spires, or Tinkertown catwalks. Tiers: *Iron Claw Hook*, *Pneumatic Steam Hook*, *Spirit Tether*, *Crimson Viper Chain*, and *Astral Anchor Line*. `[Z]` *Reel Pull*, `[X]` *Zip Slam*, `[Shift+C]` *Tether Cyclone*.
- **Slot `[4]` Arcane Pathway Powers (Unlocks at Shrine):** `[Z]` *Path Bolt*, `[X]` *Path Distortion*, `[Shift+C]` *Domain Burst*.

### Tactical Mechanics to Master
1. **3-Hit Melee Cadence & Spell-Weave:** Follow a melee combo hit immediately with `[Z]`/`[X]`/`[Shift+C]` for a **+30% Spell-Weave Bonus**.
2. **Critical Parry (`[F]`):** Pressing `[F]` within **`0.16s`** before a golden **`[!]`** telegraph lands triggers a **Critical Parry**—shattering Arcane Guard Shields and stunning the attacker. (`0.16s–0.36s` triggers a **Semi-Parry**.)
3. **Perfect Dodge (`[Q]`):** Rolling inside the attack window grants **`0.35s` of invulnerability frames**, refunds **`+25 Stamina`**, and charges a **`+35% Counter Strike`**.
4. **Gunplay & Headshots:** Holding RMB (`L2`/`LT`) tightens gun bloom over the shoulder; upper-hitbox shots trigger **critical headshot multipliers**.
5. **ARK-Style Torpor Knockouts:** Heavy blunt weapons, Gauntlets, and stun hits build **Torpor** on wild creatures, knocking them unconscious for double spirit/loot rewards!
6. **Target Lock, Combat VFX & Boss Phase II:** Press `[L]` or Middle Mouse to open the live target panel. `CombatJuiceVFX` displays floating damage/`CRIT`/`PARRY`/`STAGGER` popups, spark bursts, parry shockwave rings, ground danger rings, and Shiny! sparkles alongside local micro hit-stop. Bosses and Alpha creatures enter **Phase II at 50% HP**, becoming faster, stronger, and more aggressive.
7. **Epic Fight Weapon-Class Motion & Stances (`[Shift+R]`):** Weapon families execute distinct lunges, torso twists, and squash-stretch arcs (including scythe swings).

---

## 4. 30 Original Arcane Paths, 100-HP Progression, Alchemy & Realistic Forging

### 100-HP Baseline & Derived Pools
- **Starting Max HP:** Every Level 1 character begins at **`100` Max HP** (`BASE_MAX_HP = 100.0`). Because HP revolves around 100, armor bonuses (`+10` to `+150`), heals (`+25` to `+35`), and monster hits (`6` weak to `33` boss before level scaling & armor DR) read directly as percentages of a starting health bar.
- **Scaling:** Leveling grants **`+5` Max HP/level**, Strength adds **`+1` HP/point**, Stamina adds **`+0.5` HP/point**, and *Forged Bastion* (`a_armor_mast`) grants **`+40` Max HP & `+10%` DR**.

### Sequence Ascension (`Sequence 9 -> Sequence 0`)
- All 30 original pathways advance through **Alchemist Vesper's Ritual Cauldron** (`8, 0.7, -6`):
  - **Paths:** *Seer of Fog, Chronos Weaver, Rift Walker, Mind Architect, Solar Herald, Tempest Sovereign, Ivory Scholar, Penitent Shade, Nocturne Veil, Pale Ferryman, Dusk Colossus, Calamity Witch, War Marshal, Arcane Hermit, Forge Savant, Fate Spinner, Verdant Matron, Crimson Lunar, Abyssal Maw, Bound Wraith, Shadow Sovereign, Law Arbiter, Mirage Dancer, Gilded Miser, Iron Orator, Ash Nomad, Waking Dreamer, Soul Broker, Thorn Penitent, Star Magistrate*.
- **Brewing Recipe:** `1 Astral Essence` + `1 Moonlight Herb`. Consuming the digested potion steps down one Sequence (`Seq 9 -> 8 -> ... -> 0 True God`), scaling Spirit & Power! (*Ritual Savant* also restores **`+35 HP`** — `35%` of base HP.)

### Realistic Forge, Smeltery, Create & Kitchen (`-8, 0.6, -6`)
- Forging any weapon requires **`2 Iron Ingots`** plus matching **Heat** and **Hammer Timing** sliders:
  - **Sweet Spots:** Heat **`72%` (`0.72`)** and Hammer Timing **`85%` (`0.85`)**.
  - Closer precision rolls higher rarity tiers: **Common** (`1.0×`) -> **Rare** (`1.25×`) -> **Epic** (`1.55×`) -> **Legendary** (`1.95×`) -> **Mythic** (`2.50×`).
- **Workshop Station Tabs (`[I]` or `[E]` on Station):** Includes wrapping tabs for **Smeltery** (live molten pour & embers), **Create & Flux** (animated brass/copper conveyor mill), and **Kitchen & Perfumes** (food buffs and dialogue affinity perfumes), with **drag-and-drop Player Bag ↔ Workstation storage** and **`A–Z` / `Qty` sorting**.
- **14 Wearable Armor Sets** (purchased at Merchant Amara or earned): range from *Leather Trenchcoat* (`45g`, `8% DEF`, `+10 HP`) up to *Oni Hanpon War-Armor* (`240g`, `38% DEF`, `+90 HP`), *Oni Tennen Spirit-Suit* (`265g`, `40% DEF`, `+100 HP`), *Dragonsteel Sovereign Plate* (`310g`, `44% DEF`, `+125 HP`), and *Astral Archon Regalia* (`360g`, `48% DEF`, `+150 HP`).

---

## 5. Armament `[H]` & Observation `[Shift+H]` Aura Tutors (Blox Fruits Style)

Seek two specialized trainers in the world with voiced lines:

| Aura Discipline | Trainer & Location | Unlock Cost | Progression & Effect |
| :--- | :--- | :--- | :--- |
| **Armament Aura `[H]`** | **Master Kenji** *(East of Dawnlight Hub, `x=34, z=18`)* | **75g** | Levels every melee/gauntlet/claw/blade hit while active across **6 visual coverage stages**: Stage 0 *Knuckles* (`0 XP`) -> Stage 1 *Forearms* (`15 XP`) -> Stage 2 *Full Arms* (`45 XP`) -> Stage 3 *Arms & Torso* (`95 XP`) -> Stage 4 *Upper & Legs* (`175 XP`) -> Stage 5 *Full-Body Sovereign Aura* (`300 XP`). Scales damage **`1.12× -> 1.40×`** and defense reduction **`10% -> 30%`**. |
| **Observation Aura `[Shift+H]`** | **Seer Kora** *(Whisperwoods Ridge, `x=-28, z=-34`)* | **100g** | Grants **auto-dodge Instinct charges** (starts at **2**, upgrades up to **8–11** with Skill Tree & XP). Recharges every **`6.5s`** and earns Instinct XP every time you auto-dodge an incoming blow while Observation Aura is active! |

---

## 6. The 45-Node Skill Tree (`[N]` / `[K]`)

Earn Skill Points by leveling up and clearing major milestones. Open **`[N]`** (or **`[K]`**) to specialize across **5 Branching Pillars × 9 Nodes = 45 Nodes**:

1. **I. Vanguard & Brawler** — *T1 Combat Stance -> Fork (`Crushing Cleave` / `Claw & Fist Tempo`) -> `Shield Shatterer`, `Seismic Finisher`, `Iron Reflexes`, `Phantom Footwork` -> Keystones **`Juggernaut`** / **`Blademaster`***.
2. **II. Grapple & Acrobatics** — *T1 Tether Mastery -> Fork (`Kinetic Zip-Slam` / `Thermal Aim-Glide`) -> `Tether Cyclone`, `Viper Hook-Break`, `Skyline Long-Line`, `Shadow Acrobat` -> Keystones **`Sky Reaper`** / **`Gale King`***.
3. **III. Waypoint & Astral Mobility** — *T1 Waygate Attunement -> Fork (`Astral Blink Art` / `Anchor Architect`) -> `Phase Stride`, `Rift Ambush`, `Compass Cartography`, `Quick Recall` -> Keystones **`Rift Lord`** / **`Omnipresent`***.
4. **IV. Arcane Pathway & Spell-Weaving** — *T1 Spirit Conduit -> Fork (`Arcane Distortion` / `Spell-Weaver's Flow`) -> `Domain Expansion`, `Astral Overload`, `Spirit Siphon`, `Ritual Savant` -> Keystones **`Cataclysm`** / **`Archon`***.
5. **V. Aura (Haki), Bloodline & Survival** — *T1 Awakened Will -> Fork (`Obsidian Hardening` / `Sixth Sense`) -> `Conqueror's Impact`, `Forged Bastion` (`+40 Max HP`), `Ancient Bloodline`, `Silver-Tongue Envoy` -> Keystones **`Aura Sovereign`** / **`Instinct Sage`***.

### Respec & Reversibility Rules
- **Leaf Node Undo:** Any unlocked node with no unlocked children can be refunded cleanly for **`15g`** (free in Creative Mode).
- **Full Branch Reset:** Click **Full Respec** inside `[N]` (or `/skill respec`) to refund **all spent Skill Points** for **`50g`** (free in Creative Mode).
- **Creative Free Unlocks & Route Planner:** In Creative Mode, unlocking individual nodes or an entire planned prerequisite route is free (`0 SP`), while still enforcing branch prerequisites.
- **Meditation Breakthroughs Preserved:** Permanent HP and Spirituality surges from Meditation Sequence breakthroughs are tracked separately and never overwritten when respec'ing or syncing skill tree bonuses.
- **Tier-4 Keystones** (`2 SP`) require **both Tier-3 nodes** beneath that side of the branch.

---

## 7. Open World, Endless Chunk Streaming, Building, Taming & 11 Biomes

### Endless `24×24m` Chunk Streaming & Seeded Procedural World (`2000m` Globe-Wrap)
The world spans roughly **3.5 km across** inside a **`2000m` globe-wrap** and streams dynamically in **`24×24m` procedural chunks** driven by your **World Seed** (`FastNoiseLite`):
- **Minecraft-Style Terrain & Underground Detail:** Continuous rolling hills, terraced cliff ledges, winding river channels with water ribbons, deep sunken cavern pockets, **6 natural caves**, **12 wilderness biome landmarks**, scattered biome flora/ruin rings, **5 mineable ore veins** (*Iron Ore, Silver Quartz, Sunstone, Frost Crystal, Astral Mithril*), and exact shared-vertex cross-chunk border stitching.
- **8 GB RAM / Mechanical HDD Budget:** Lookahead priority queueing builds **`1` chunk/frame** on 8 GB / Low Power devices (**`2`/frame** otherwise) directly along your camera & velocity vector, backed by a **Warm Mesh Cache** and distance-aware **LRU eviction** so flying, grappling, driving, or riding maintains smooth FPS.
- **11 Biomes & 12 Far Towns:**
  - **Dawnlight Town / Ironspire Metropolis & Tinkertown Clockwork District** (Center dry plateau & Southeast brass plateau; `19/19` buildings elevated above water)
  - **Emerald Whisperwoods** (West/Northwest woodland canopy & shrines)
  - **Sunscorch Desert** (Northeast red mesas & sandstone ridges)
  - **Frostpeak Tundra** (Southwest snow peaks & ice spires)
  - **Obsidian Ashlands** (North volcanic basalt & Alpha Boss lair)
  - **Verdant Heartlands** (South rolling grassland)
  - **Mirrorlake Marshes** (Far West wetlands)
  - **Crimson Canyons** (Southeast red-rock mesas)
  - **Skyreach Peaks** & **Starfall Plateau** (Far rim: high mountains and violet crater highlands)
  - **Harbor of Dawn / Azure Coast & Sea** (Gulf, shoreline, **Odyssey Sanctuary**, & the Endless Sea)

**12 far towns** (Greenhollow, Mirrormoor, Whisper's End, Cindergate, Dunerest, Cragmoor, Frosthaven, Skyreach Hold, Starfall Rest, Ashen Bastion, Saltwind Cove, Gulfside Landing) each have huts, an Innkeeper and a Wayfarer to talk to, and an **Astral Waygate** (19 in total) — plus **15 Pathway Shrines**, ancient ruin rings scattered through the wilds, and **wild creatures that spawn as you explore** (levels rise the farther you roam from the hub). Steam-Cars wait in Greenhollow, Dunerest, Cragmoor and Frosthaven.

### Mining, Building, Terraforming (`[Shift+B]`) & Persistent ZSTD Region Files
- **Mine Ore Veins (`[E]` or `/mine`):** Walk beside glowing ore boulders out in the wilds and press `[E]` to crack them open for *Iron Ingots*, *Silver Quartz*, *Sunstone*, *Frost Crystals*, and *Astral Mithril*.
- **Build & Terraform Mode (`[Shift+B]`):** Press **`[Shift+B]`** (or type `/build`) to open the translucent 3D placement cursor and cycle tools with `[` / `]`:
  - **Sculpt (`Dig` / `Raise`):** Deform terrain across chunk boundaries with `LMB`.
  - **Structures (`Stone Block`, `Stone Wall`, `Torch`, `Camp Bed`, `Astral Portal`):** Place with `LMB` or dismantle the nearest structure with `RMB`. Sleeping/resting at a placed **Camp Bed** (`[E]`) restores health and sets your respawn point; placing an **Astral Portal** registers it immediately in your **`[M]` JourneyMap** Waygate list!
- **Batched ZSTD Chunk Persistence (`r.<rx>.<rz>.zstd`):** Every terrain sculpt, mined ore vein, placed structure, and visited Fog-of-War tile automatically saves per World Seed & save slot in compressed **`16×16` chunk region files**, unloading cleanly and restoring faithfully whenever you revisit or reload a save.

### Live HUD Minimap & `[M]` JourneyMap Fog-of-War
- A **top-right Minimap** updates smoothly as you enter new chunks or rotate your heading, and opening **`[M]` JourneyMap** reveals explored terrain colors across the realm alongside markers for Towns, Shrines, Waygates, Camp Beds, and placed Astral Portals.

### 3-Layer Fast Travel, Vehicles & ARK Creature Mounts
1. **Astral Waygates (`[M]`):** Discover beacons across the realm (plus any player-built Astral Portals) to warp out of combat (locked if enemies are within `14m`).
2. **Personal Astral Anchors (`[U]`):** Place up to **2 portable teleport markers** anywhere (`3` with Skill Tree *Omnipresent*).
3. **Astral Blink (`[G]`):** Instant **`14m`** directional phase blink once awakened (`22 Spirit`, `5s` cooldown).
4. **Boardable Vehicles (`[E]`):** Drive **Victorian Steam-Cars** on land (`24 m/s`, `Shift` Turbo) and captain **4-tier Sailing Boats / Galleons** on the waves at Harbor of Dawn.
5. **ARK-Style Creature Taming & Riding (`[E]`):** Knock any wild creature unconscious with blunt/Gauntlet Torpor hits, press `[E]` to tame it into a loyal companion, and press `[E]` again to mount & ride across chunks with automatic lookahead streaming (`[E]` dismounts).

### 34 Non-Chibi Creatures, 4 Shiny! Variants & 3 Anti-Cheese Bosses (`8` Classes · `16` Mechanics)
- **Catalog:** `30` core classification species plus expanded non-chibi fauna (`34` verified species total), **`4` rare `Shiny!` variants** (*Solar-Gilded*, *Abyssal-Prism*, *Astral-Flame*, *Frost-Crystal*), **`3` anti-cheese bosses**, and collectable **Taros Soul Orbs**.
- **Temperaments:** Peaceful creatures (*Mossback Strider, Glimmer Stag*) never attack unprovoked; Neutral creatures (*Dune Carapace, Glacial Mammoth, Clockwork Stalker, Steam Sentinel, Oni-Tennen Suit, Tide Snapper, Magma Golem*) defend themselves when attacked; Aggressive hunters & Alpha Bosses (*Oni-Hanpon, Sea Serpent, Reef Leviathan, Alpha Taros Rex, Abyssal Kraken*) engage on sight!
- **Loot:** Defeating creatures awards both **class-shared drops** (*Monster Hide, Dragon Scale, Chitin Plate, Sea Pearl, Spirit Essence, Brass Gear, Oni Horn, Sun-Baked Scale*) AND **unique species drops** (e.g., *Hanpon War Mask, Tennen Spirit Armor Core, Abyssal Serpent Fang, Alpha Taros Crown-Tooth, Kraken Ink-Heart*).
- **1v1 Duels (`/duel`):** Challenge any summoned or wild creature to an isolated **1v1 arena duel** with no outside interference via `/duel start [species]`.

---

## 8. 100 Quests, 140 Achievements & Survival

- **Act I — The Shattered Deck (`40` Main Quests):** Guides you from awakening a Shrine and learning Aura across the Whisperwoods, Sunscorch Desert, and Frostpeak Tundra right to Tinkertown's gates.
- **Act II — The Gears of Tinkertown (`40` Main Quests):** Soft-gated behind completing **40/40 Act I Quests** (free roam remains completely open!), culminating in cleansing Tinkertown, battling *Oni-Hanpon* & *Oni-Tennen Suit*, sailing past the *Sea Serpent*, and slaying the *Alpha Taros Rex*.
- **Optional Side Quests (`20` Quests):** Non-required missions covering sailing galleons, steam-cars, 1v1 duels, alchemy, library rumors, and waygate cartography.
- **140 Achievements & Browser (`[J]`):** **All 100 quests** automatically unlock their own achievement before completion rewards fire, alongside **40 Minecraft-style action & carrying achievements** (*Taking Inventory*, *Let There Be Light*, *Not Today!*, *Trophy Collector*, *Lights Out!*). Open the tabbed **`[J]` Journal** to search, filter, and inspect progress bars across all 140 achievements.
- **Quest Tracker & Gold Compass Marker:** Use the **Track** buttons inside **`[J]`** (or `/mission track <id>`) to pin any Main or Side Quest to the persistent HUD Active Quest Tracker card and display a gold compass marker (also summarized inside OpenXR VR HUD). Guild Bounties award real gold pounds & materials and persist across saves.
- **Neutral Banner (`45g`):** World races roll initial Favorability (`-35` to `+35`) affecting Merchant pricing. Buy & raise the **Neutral Banner** from Merchant Amara to reset all racial trade bias cleanly to `1.0×`.
- **Survival & Saving:** Watch **Hunger** and **Hydration** (`Supply Bundle` at Merchant Amara restocks `100%`). Press `[M]` -> **Save Game** or type `/save` anytime; autosaves trigger after quests and persist your World Seed alongside ZSTD chunk region edits and Fog-of-War.

---

## 9. Compass Navigation, Minecraft Keybinds, Creative Menu & Console Commands (`/`)

Press **`T`** for Java Chat or **`/`** for the Command Console at any time:

- **Minecraft-Style Creative Spawn Menu (`[E]` / `[I]` in Creative Mode, or `/creative`):**
  - Open **9 searchable tabs** (*Search All*, *Weapons & Shields*, *Armor & Tools*, *Materials & Ores*, *Food & Elixirs*, *Fruits & Vehicles*, *Build & Stations*, *Creatures & NPCs*, *Powers & World*) to spawn, grant, equip, place, summon, or configure items, rarity/quantity, creature level/shiny/tamed flags, pathways, sequences, races, Aura stages, time, weather, and quick actions.
- **Minecraft Keybind Preset (`[Esc]` Settings → `Keyboard Layout` or `/keybinds minecraft|default`):**
  - **Minecraft Preset:** `[WASD / Arrow Keys]` Move · `Mouse` / `RMB-Drag` Look · `[E]` Creative/Inventory · `[I]` Inventory/Creative · `[R]` Interact · `[Shift]` Crouch · `[Ctrl]` Sprint · `[1]`–`[9]` Hotbar/Fruits/Spyglass · `[F3]` XYZ/Chunk/Biome/Speed/FPS Debug Overlay · `[F5]` Camera · `[T]` Chat · `/` Commands · Double-Tap `Space` Fly.
  - **Default Preset:** `[WASD / Arrow Keys]` Move · `Mouse` / `RMB-Drag` Look · `[E]` Interact · `[I]` Inventory/Creative · `[Shift]` Sprint · `[Ctrl]` Crouch.

- **Compass Auto-Navigation:**
  - `/compass move` or `/compass NE` — Point your hands-free auto-walk toward any cardinal/intercardinal heading (`N, NE, E, SE, S, SW, W, NW`) or degree bearing.
  - `/compass pause` / `/compass resume` / `/compass stop` — Pause mid-walk or turn off auto-walk cleanly (manual `WASD` / `Arrow Keys` overrides automatically).
  - `/compass target waygate` (or `shrine`, `hub`, `tinkertown`) — Locks heading automatically to the nearest landmark.
- **World Streaming, Building & Sandbox Shortcuts:**
  - `/torch` — Toggle your handheld torch (same as `[B]`).
  - `/seed [value|random]` — Inspect, set a deterministic World Seed, or roll a fresh procedural seed.
  - `/build [dig|raise|block|wall|torch|bed|portal|off]`, `/mine`, `/chunkinfo`, and `/chunks <1-6>` — Control Build Mode, harvest nearby ore veins, inspect ZSTD region counts, and tune chunk radius (`3×3` up to `13×13`).
  - `/gmc` / `/gms` — Toggle Creative Mode (**Double-Tap `Space` to Fly**, unlimited resources, free Skill Tree unlocks & Respec, switch any of the 30 Pathways live) vs. Survival Mode.
  - `/controller status|reset|layout|vibration|aimassist|invert` — Configure controller presets and tuning directly from chat.
  - `/settings [reset]` & `/resetchar` — Inspect or reset all `[Esc]` Settings tabs back to defaults, or respawn safely at your Camp Bed / Hub bed.
  - `/camera 1|2|3` (or `F5`), `/weather <clear|overcast|rain|wind|snow|blood_tempest|ash_blizzard|astral_maelstrom|crisis|status> [duration_sec]`, `/duel start Oni_Hanpon`, `/preset low_power|balanced|effect|high_res|ultra`, `/fx high_res|high|balanced|low_spark|off`, `/chunks 2` (`5×5` default), `/pause` / `/resume`, `/help`.

For **every syntax pathway, option, and argument**, read [lotm_vertical_slice/WIKI_COMMANDS.md](lotm_vertical_slice/WIKI_COMMANDS.md).

---

## 10. Shipped Phase 2, Wave 2, Omni-Surface PBR & `v1.7.2` Systems

- **Racial Attachments & Full-Body VR/Desktop Articulation (`v1.7.2`):** Unified bone-attached traits across all `10` playable races, `26` external GLBs, and fallback rig (eliminating floating/duplicated/backwards/overscaled parts), plus universal character-space procedural articulation (`skeleton_changed` auto-rebind, 2-bone IK across idle/walk/run/fly/swim/grapple) and OpenXR VR full-body IK (HMD head/neck/spine/crouch, dual arm IK, wrists, finger curl, ground-planted foot stepping, head hidden in VR and restored on teardown).
- **Creative Menu, Minecraft Keybinds & Core System Fixes (`v1.7.2`):** 9-tab Creative Spawn Menu (`/creative`), `Keyboard Layout: Default | Minecraft` (`/keybinds`), `[F3]` Debug overlay, Quest/Guild Bounty/Achievement/Skill Tree bug fixes, tabbed `[J]` Journal + 140-Achievement Browser, Active Quest Tracker HUD + gold compass marker, and Creative free skill/route unlocks.

- **Omni-Surface PBR & Fluid Shader Architecture (`v1.7.1`):** `12` GL Compatibility-safe `.gdshader` files (including `omni_surface_master.gdshader` and `omni_fluid_energy.gdshader`) and **`44` calibrated domain presets** in `omni_surface_library.gd` across `6` matrices wired to all **`32` seamless `512×512` PBR+ORM profiles** (`96/96` PNGs), driving world terrain, Dawnlight architecture, smeltery, Create mill/conveyor, aqueduct, landmarks, dynamic weather wetness, enemies, and weapons.
- **Dawnspire Arcane Academy, Guildhall & 6-Volume Saga:** Gothic limestone **Dawnspire Arcane Academy & Great Hall**, **Taros Adventurers' & Ascendants' Guildhall** (`GuildBountyPanel`), Cathedral & Blackthorn Watch-House with quoins/buttresses/corbels/sconces/banners/rugs, plus the playable **6-Volume Saga** (part of the 27-volume chronicle).
- **Industrial & Diegetic 3D Systems:** **Modular Smeltery** (live molten pour & embers), **Create Kinetics** mill & animated brass/copper conveyor, **Thermodynamics & Aqueduct** scrolling foam water flow, **Food, Perfumes & System Stat Sheet v4.2 (`[C]`)**, and **Meditation / Cultivation (`[V]`)**.
- **Top-50 Wave 2 HUD, VFX & Narrative:** `16` procedural vector HUD icons (`HudIconPainter`), animated modal transitions, drag-and-drop bag ↔ workstation storage + `A–Z`/`Qty` sort, hotbar bounce & reactive HP/MP/ST pulse, low-HP red vignette, non-blocking Ascension Ready banner, spark bursts / parry shockwave & danger rings (`CombatJuiceVFX`), branching NPC dialogue with perfume-aware affinity & camera framing, **OpenXR VR** runtime support, and **12 deterministic wilderness biome landmarks**.
- **26 Adult Character Variants & Shared NPCs:** `18` Quaternius (`CC0 1.0`) adult rigs + `8` Vault Models (`CC-BY 4.0`) stylized heroes normalized via Blender, shared across both the Character Creator and randomized village NPCs.
- **34 Non-Chibi Creatures, 4 Shiny! Variants & 3 Anti-Cheese Bosses:** Grounded non-chibi fauna plus `4` rare `Shiny!` variants (*Solar-Gilded*, *Abyssal-Prism*, *Astral-Flame*, *Frost-Crystal*), `3` Anti-Cheese Boss encounters, and collectable **Taros Soul Orbs**.
- **25+ CC0 Weapons & 3D Grapple Hook:** Expanded melee/ranged CC0 arsenal paired with physics-driven 3D grapple hook traversal.
- **4-Tier Sailing Boats & 9 Mystic Fruits (Mine Piece-Inspired):** Craft and sail `4` vessel tiers from Harbor of Dawn and wield `9` Elemental, Beast-Form, or Arcane Mystic Fruits (deep ocean water weakens fruit users).
- **ARK / S+ / CS / CKF Crafting & Shelter Building (Zero Level Locks):** All workstations, shelter pieces, job houses, ship parts, charms, and elixirs unlock at **Level 1+**—pulling from nearby station storage first. Includes **6 Starting Jobs**, **36 Profession Level-Up Items**, and **5-Tier Villager Trades**.
- **Minecraft 20-Minute Day/Night, Beds & Insomnia:** Full 20-minute solar cycle; rest at placed Camp Beds or Canopy Beds to restore health and stave off rising Insomnia.
- **JourneyMap Standard-Color Minimap, 6 Natural Caves & Odyssey Sanctuary:** Color-coded minimap with legend, `6` explorable crystal caves, the coastal **Odyssey Sanctuary** island, **Arcane Spyglass (`F4` / `.`)**, and **Creature Finder (`F6`)**.
- **Real-Life Human Voices, Custom Drop-In & Interaction-Only Audio:** Natural human voice synthesis that speaks only on direct NPC interaction, plus custom voice drop-in support.
- **Top-50 UI/UX & Valorant/Apex Gated Tutorial Mode:** Includes a Radial Wheel (`[Tab]`), Dynamic Crosshair, outlined Top Compass bar, Colorblind Accessibility presets, and a step-by-step gated tutorial mode for new saves.
