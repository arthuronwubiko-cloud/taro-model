# Legends of the Taros: The Day Has Come — Complete Player Commands Wiki

> **How to Use Commands:** Press **`/`** in-game to open the **Command Console**, type any command below, and press **`Enter`** to run it (press **`Esc`** to close). Every player can use these commands in solo or hosted sessions.
>
> **Notation Guide:**
> - `<required>` = required argument
> - `[optional]` = optional argument (has a default value if omitted)
> - `a|b|c` = choose one of the listed exact values

---

## 1. Compass Navigation, Movement & World Pause (`/compass`, `/pause`, `/resume`)

Control your heading, move directly by compass bearing, auto-walk hands-free toward landmarks, or pause/resume movement and the world clock directly from the command bar.

| Command | Aliases | Exact Options / Arguments | What It Does | Example |
| :--- | :--- | :--- | :--- | :--- |
| `/compass status` | `/nav` | *(none)* or `status` | Displays your current compass bearing (`N 000°`), active auto-move target, and whether movement/world is paused. | `/compass status` |
| `/compass <dir>` | `/nav <dir>` | `N`, `NE`, `E`, `SE`, `S`, `SW`, `W`, `NW`, `North`, `East`, `South`, `West`, or any angle `0–359` | Rotates your character and compass heading immediately to face that exact direction. | `/compass SE` or `/compass 135` |
| `/compass move <dir> [dist]` | — | `<dir>` = cardinal or `0–359`; `[dist]` = `2–400` meters (default `25`) | Moves you directly along that compass direction by `dist` meters, snapping safely to terrain height (or keeping altitude if flying). | `/compass move E 60` |
| `/compass walk <dir>` | `/compass auto <dir>` | `<dir>` = cardinal or `0–359` | Starts hands-free **Compass Auto-Walk** in that direction until you run `/compass pause` or `/compass stop`. | `/compass walk NW` |
| `/compass target <place>` | — | `hub`, `tinkertown`, `harbor`, `whisperwoods`, `desert`, `tundra`, `ashlands`, `shrine` | Locks your compass onto a landmark or Unknown Pathway Shrine and auto-walks toward it. | `/compass target tinkertown` |
| `/compass pause` | `/pause` | *(none)* | **Pauses** compass auto-move, freezes the world day/night clock, ocean waves, and all wild creatures while keeping the command console active. | `/compass pause` |
| `/compass resume` | `/resume`, `/unpause` | *(none)* | **Resumes** compass auto-move, the world clock, waves, and wild creatures. | `/compass resume` |
| `/compass stop` | — | *(none)* | Cancels active compass auto-walk completely without pausing the world. | `/compass stop` |

---

## 2. Game Mode, Creative Flight & Player Controls

| Command | Aliases | Exact Options / Arguments | What It Does | Example |
| :--- | :--- | :--- | :--- | :--- |
| `/help` | `/?` | `1`, `2`, or `3` | Displays in-game command help pages. | `/help 2` |
| `/gamemode <mode>` | `/gm`, `/gmc`, `/gms` | `creative`, `c`, `1` (Creative) **or** `survival`, `s`, `0` (Survival) | Switches between **Creative Mode** (Flight, God Mode, Unlimited HP/Stamina/Spirit/Hunger, Instant Pathway Switching) and **Survival Mode**. | `/gamemode creative` |
| `/fly` | — | *(none)* | Toggles 3D Creative Flight (`Space` = Ascend, `Ctrl` = Descend, `Shift` = Fast Boost). You can also double-tap `Space` in Creative Mode. | `/fly` |
| `/god` | — | *(none)* | Toggles God Mode (total immunity to enemy damage). | `/god` |
| `/heal` | — | *(none)* | Fully restores HP, Stamina, Spirituality, Hunger (`100%`), and Hydration (`100%`). | `/heal` |
| `/speed <mult>` | — | Any number `0.5` – `5.0` (default `1.0`) | Multiplies your walking, sprinting, vehicle, and Creative Flight speed. | `/speed 2.5` |
| `/camera <view>` | `/cam`, `/view`, `/pov` | `first` (`1`, `fp`), `third` (`back`, `2`), `front` (`selfie`, `3`), or `cycle` | Switches between all 3 Minecraft-style camera perspectives: **First-Person**, **Third-Person Back**, and **Third-Person Front** (also bound to **`F5`**). | `/camera first` |
| `/creative` | — | *(none)* | Opens the **Minecraft-Style Creative Spawn Menu** (also bound to **`[E]` / `[I]`** in Creative Mode), with 9 searchable tabs to spawn/grant/equip/place/summon items, gear, fruits, buildings, creatures, NPCs, pathways, sequences, races, and quick actions. | `/creative` |
| `/keybinds <preset>` | `/keys`, `/controls` | `default` **or** `minecraft` | Switches between **Default** (`E`=Interact, `I`=Inventory, `Shift`=Sprint, `Ctrl`=Crouch) and **Minecraft** (`E`=Inventory/Creative, `Shift`=Crouch, `Ctrl`=Sprint, `R`=Interact) keyboard presets and persists the choice in settings. | `/keybinds minecraft` |
| `/torch` | — | *(none)* | Toggles your handheld torch ON/OFF (handled by `HUDController.submit_chat_or_command`; also bound to **`[B]`**). | `/torch` |

---

## 3. Arcane Pathways (`/pathway`) & Sequence Ranks (`/sequence`)

| Command | Aliases | Exact Options / Arguments | What It Does | Example |
| :--- | :--- | :--- | :--- | :--- |
| `/pathway <option>` | `/path` | Any Pathway name below (prefix match supported), `random`, `list`, or `none` / `unawakened` | Instantly switches your Arcane Pathway at any time (automatically advances from Unawakened to Seq 9 if needed). | `/pathway Chronos Weaver` |
| `/sequence <rank>` | `/seq` | Integer `0` through `9` (`9` = Initiate, `5` = Mid-Sequence, `4` = Demigod, `0` = True Deity) | Sets your Sequence Rank and scales Max Spirituality accordingly. | `/sequence 4` |

### All 30 Valid Arcane Pathways (+ Unawakened Reset)

| # | Pathway Name | # | Pathway Name | # | Pathway Name |
| :-: | :--- | :-: | :--- | :-: | :--- |
| 1 | `Seer of Fog` | 11 | `Dusk Colossus` | 21 | `Shadow Sovereign` |
| 2 | `Chronos Weaver` | 12 | `Calamity Witch` | 22 | `Law Arbiter` |
| 3 | `Rift Walker` | 13 | `War Marshal` | 23 | `Mirage Dancer` |
| 4 | `Mind Architect` | 14 | `Arcane Hermit` | 24 | `Gilded Miser` |
| 5 | `Solar Herald` | 15 | `Forge Savant` | 25 | `Iron Orator` |
| 6 | `Tempest Sovereign` | 16 | `Fate Spinner` | 26 | `Ash Nomad` |
| 7 | `Ivory Scholar` | 17 | `Verdant Matron` | 27 | `Waking Dreamer` |
| 8 | `Penitent Shade` | 18 | `Crimson Lunar` | 28 | `Soul Broker` |
| 9 | `Nocturne Veil` | 19 | `Abyssal Maw` | 29 | `Thorn Penitent` |
| 10 | `Pale Ferryman` | 20 | `Bound Wraith` | 30 | `Star Magistrate` |

*Special `/pathway` values:* `random` (rolls 1 of 30 randomly), `list` (prints all 30 in chat), `none` / `unawakened` (resets to `Unawakened Mortal`).

---

## 4. Bloodline Races (`/race`)

| Command | Exact Options / Arguments | What It Does | Example |
| :--- | :--- | :--- | :--- |
| `/race <option>` | Any of the 10 Race names below (prefix match works), `reroll`, or `list` | Instantly changes your Bloodline Race, updates your active Bloodline Ability (`[Shift+V]`; `[V]` meditates), and rolls a subtle individual visual variation. | `/race Dragonborn` |

**All 10 Valid Races:**
`Human` · `Highlander` · `Sanguine` · `Giant-Kin` · `Ironforge Dwarf` · `Elf-Descendant` · `Spirit-Touched` · `Abyss-Blood` · `Mermen` *(Aquatic)* · `Dragonborn`

---

## 5. Items, Economy, Weapons & Grappling Hooks (`/give`)

| Command | Exact Options / Arguments | What It Does | Example |
| :--- | :--- | :--- | :--- |
| `/give gold [amt]` | Integer (default `100`) | Grants Gold Pounds. | `/give gold 500` |
| `/give gems [amt]` | Integer (default `5`) | Grants rare Race Gems (used to reroll races in `[Tab]`). | `/give gems 10` |
| `/give xp [amt]` | Integer (default `100`) | Grants Experience Points and triggers level-ups automatically. | `/give xp 1500` |
| `/give weapon [index]` | Integer `0` – `53` (default `0`; `46–49` = Gauntlets, `50–53` = Fighting Claws) | Grants a **Mythic-tier** version of that weapon and equips it to Slot `[2]`. | `/give weapon 53` |
| `/give armor [index]` | Integer `0` – `13` (default `0`) | Grants and equips one of the **14 Armor Sets** (Damage Reduction + Max HP Bonus). | `/give armor 13` |
| `/give hook [tier]` | Integer `0` – `4` (default `1`) | Grants that Grappling Hook tier and equips it to Slot `[3]`. | `/give hook 4` |
| `/give banner` | *(none)* | Grants and raises the **Neutral Banner** (`1.0×` neutral trade prices). | `/give banner` |
| `/give bundle` | *(none)* | Grants `+10` Iron Ingots, `+5` Spirit Crystals, `+5` Moonlight Herbs, and `+3` Astral Essence. | `/give bundle` |
| `/haki <action>` | `status`, `unlock`, `armament`, `observation`, `stage <0-5>` | Controls **Blox Fruits-style Armament Aura (`[H]`)** and **Observation Instinct (`[Shift+H]`)** (normally learned from voiced tutors Master Kenji & Seer Kora). | `/haki stage 5` |
| `/skill <action>` | `status`, `points <n>`, `unlock <id>`, `refund <id>`, `respec` | Manages the **5-Branch / 45-Node Skill Tree (`[N]` / `[K]`)** (Combat, Grapple, Waypoint, Arcane, Aura). Supports Leaf-Node Undo (`15g` / Free in Creative) and Full Respec (`50g` / Free in Creative). | `/skill points 10` |

### Gauntlets & Fighting Claws (`/give weapon <46-53>`)
- **Gauntlets:** `46` Iron Knuckle Gauntlets · `47` Brass Steam-Fist Gauntlets · `48` Dragonscale Cestus Gauntlets · `49` Obsidian Oni-Brawler Gauntlets
- **Fighting Claws:** `50` Steel Tiger Claws · `51` Raptor-Talon Fighting Claws · `52` Mermen Coral-Fang Claws · `53` Astral Shadow-Reaper Claws

### All 14 Armor Sets (`/give armor <0-13>`)
`0` Leather Trenchcoat · `1` Ironspire Watch Coat · `2` Chainmail Hauberk · `3` Whisperwoods Ranger Garb · `4` Sunscorch Desert Mail · `5` Frostpeak Fur-Plate · `6` Tinkertown Brass Exo-Plate · `7` Mermen Abyssal Scale-Mail · `8` Sanguine Crimson Vestments · `9` Steel Knight Cuirass · `10` Oni Hanpon War-Armor · `11` Oni Tennen Spirit-Suit · `12` Dragonsteel Sovereign Plate · `13` Astral Archon Regalia

### All 5 Grappling Hook Tiers (`/give hook <0-4>`)
- `0` — **Iron Claw Hook** (`38m` range, `22` pull)
- `1` — **Pneumatic Steam Hook** (`48m` range, `28` pull)
- `2` — **Spirit Tether** (`58m` range, `33` pull)
- `3` — **Crimson Viper Chain** (`52m` range, `36` pull)
- `4` — **Astral Anchor Line** (`70m` range, `42` pull)

### All 46 Standard Weapons & 8 Brawler Weapons (`/give weapon <0-53>`)

| Index | Weapon Name | Type | Index | Weapon Name | Type | Index | Weapon Name | Type |
| :-: | :--- | :--- | :-: | :--- | :--- | :-: | :--- | :--- |
| `0` | Iron Shortsword | melee | `16` | Quarterstaff | melee | `32` | Spirit-Scope Marksman | firearm |
| `1` | Longsword | melee | `17` | Glaive | melee | `33` | Clockwork SMG | firearm |
| `2` | Katana | melee | `18` | Scythe | melee | `34` | Gatling Crank Gun | firearm |
| `3` | Saber | melee | `19` | Kukri | melee | `35` | Steam Blunderbuss | firearm |
| `4` | Rapier | melee | `20` | Machete | melee | `36` | Shortbow | bow |
| `5` | Greatsword | melee | `21` | Nguni Assegai Spear | melee | `37` | Longbow | bow |
| `6` | Claymore | melee | `22` | Yoruba Ida Sword | melee | `38` | Hand Crossbow | crossbow |
| `7` | Dagger | melee | `23` | Segmented Whip-Sword | melee | `39` | Siege Arbalest | crossbow |
| `8` | Parrying Dagger | melee | `24` | Twin Hook-Swords | melee | `40` | Grappling Crossbow | crossbow |
| `9` | Battleaxe | melee | `25` | Meteor Hammer | melee | `41` | Spirit Wand | arcane |
| `10` | Halberd | melee | `26` | Flintlock Pistol | firearm | `42` | Runic Staff | arcane |
| `11` | Pike | melee | `27` | Six-Chamber Revolver | firearm | `43` | Crystal Focus Orb | arcane |
| `12` | Lance | melee | `28` | Silver-Lined Revolver | firearm | `44` | Sun-Emblem Scepter | arcane |
| `13` | Warhammer | melee | `29` | Coach Shotgun | firearm | `45` | Dragonsteel Astral Blade | arcane |
| `14` | Flanged Mace | melee | `30` | Lever Carbine | firearm | | | |
| `15` | Morningstar | melee | `31` | Bolt-Action Rifle | firearm | | | |

---

## 6. ARK-Style Creatures, 1v1 Dueling & Loot Drops (`/summon`, `/duel`, `/killall`)

| Command | Aliases | Exact Options / Arguments | What It Does | Example |
| :--- | :--- | :--- | :--- | :--- |
| `/summon <species> [lvl]` | `/spawn` | `<species>` = any of the 30 species below (or `list`); `[lvl]` = `1` – `150` | Spawns an ARK-style creature `10m` in front of you with Wild Level scaling, Classification, Signature Mechanic, Torpor bar, and Special/Shared Drops. | `/summon Oni_Hanpon 100` |
| `/duel <action>` | — | `start [species] [lvl]`, `forfeit`, or `status` | Starts a **1v1 Duel** against any of the 30 species (default `Oni_Hanpon`) for `+120g`, `+150 XP`, guaranteed Special Drop, and Duel Win counter. | `/duel start Sea_Serpent 95` |
| `/killall` | — | *(none)* | Defeats and resets all active wild creatures in the world. | `/killall` |

### Shared Classification Drops (Every Creature Drops 1 From Its Class)
- **Beast:** `Monster Hide`, `Raw Prime Meat`
- **Dragon:** `Dragon Scale`, `Ember Gland`
- **Insect:** `Chitin Plate`, `Venom Sac`
- **Aquatic:** `Sea Pearl`, `Abyssal Fin`
- **Spirit:** `Spirit Essence`, `Astral Dust`
- **Construct:** `Brass Gear`, `Steam Core`
- **Oni / Yokai:** `Oni Horn`, `Cursed Talisman`
- **Reptile:** `Sun-Baked Scale`, `Fang Shard`

### All 30 Valid ARK-Style Creature Species

| Species Name | Class | Biome | Temperament | Signature Mechanic | Unique Special Drop |
| :--- | :--- | :--- | :--- | :--- | :--- |
| `Mossback_Strider` | Beast | Emerald Whisperwoods | Passive | `SHELL_FORTIFY` | Mossback Carapace |
| `Glimmer_Stag` | Spirit | Emerald Whisperwoods | Passive | `SPIRIT_DASH` | Luminous Antler |
| `Thorn_Raptor` | Beast | Emerald Whisperwoods | Aggressive | `PACK_HOWL` | Raptor Talon |
| `Canopy_Stalker` | Beast | Emerald Whisperwoods | Aggressive | `SHADOW_BLINK` | Stalker Prowl Claw |
| `Emerald_Mantis` | Insect | Emerald Whisperwoods | Aggressive | `RAZOR_SLASH` | Emerald Scythe-Limb |
| `Forest_Wyrm` | Dragon | Emerald Whisperwoods | Aggressive | `POISON_SPORE` | Verdant Dragon Heart |
| `Dune_Carapace` | Insect | Sunscorch Desert | Neutral | `SHELL_FORTIFY` | Sun-Tempered Shell |
| `Sunscale_Scorpion` | Insect | Sunscorch Desert | Aggressive | `VENOM_SPIT` | Solar Stinger Barb |
| `Sandstorm_Scarab` | Insect | Sunscorch Desert | Neutral | `SAND_BURST` | Gilded Scarab Wing |
| `Mirage_Serpent` | Reptile | Sunscorch Desert | Aggressive | `SHADOW_BLINK` | Mirage Glass Fang |
| `Solar_Basilisk` | Reptile | Sunscorch Desert | Aggressive | `FIRE_BREATH` | Basilisk Sun-Eye |
| `Frost_Direwolf` | Beast | Frostpeak Tundra | Aggressive | `PACK_HOWL` | Frostwolf Pelt |
| `Glacial_Mammoth` | Beast | Frostpeak Tundra | Neutral | `CHARGE_RUSH` | Ivory Glacier Tusk |
| `Rime_Drake` | Dragon | Frostpeak Tundra | Aggressive | `FROST_BREATH` | Rime Crystal Scale |
| `Cryo_Wraith` | Spirit | Frostpeak Tundra | Aggressive | `SHADOW_BLINK` | Frozen Soul Lantern |
| `Permafrost_Beetle` | Insect | Frostpeak Tundra | Neutral | `SHELL_FORTIFY` | Permafrost Mandible |
| `Alley_Gargoyle` | Construct | Ironspire Metropolis | Aggressive | `SONIC_SCREECH` | Obsidian Gargoyle Wing |
| `Clockwork_Stalker` | Construct | Tinkertown | Neutral | `STEAM_VENT` | Mainspring Coil |
| `Steam_Sentinel` | Construct | Tinkertown | Neutral | `STEAM_VENT` | Tinkertown Piston Core |
| `Oni_Hanpon` | Oni / Yokai | Tinkertown | Aggressive | `ONI_RAGE` | Hanpon War Mask |
| `Oni_Tennen_Suit` | Oni / Yokai | Tinkertown | Neutral | `SHADOW_BLINK` | Tennen Spirit Armor Core |
| `Ash_Wyvern` | Dragon | Obsidian Ashlands | Aggressive | `FIRE_BREATH` | Ash Wyvern Crest |
| `Magma_Golem` | Construct | Obsidian Ashlands | Neutral | `FIRE_BREATH` | Molten Basalt Heart |
| `Cinder_Moth` | Insect | Obsidian Ashlands | Aggressive | `POISON_SPORE` | Cinder Silk Powder |
| `Obsidian_Oni` | Oni / Yokai | Obsidian Ashlands | Aggressive | `ONI_RAGE` | Obsidian Kanabo Shard |
| `Alpha_Taros_Rex` | Dragon | Obsidian Ashlands | **Alpha Boss** | `ALPHA_SLAM` | Alpha Taros Crown-Tooth |
| `Tide_Snapper` | Aquatic | Azure Coast & Sea | Neutral | `SHELL_FORTIFY` | Tidal Shell Plate |
| `Sea_Serpent` | Aquatic | Azure Coast & Sea | Aggressive | `TIDE_PULL` | Abyssal Serpent Fang |
| `Reef_Leviathan` | Aquatic | Azure Coast & Sea | Aggressive | `TIDE_PULL` | Leviathan Coral Fin |
| `Abyssal_Kraken` | Aquatic | Azure Coast & Sea | **Alpha Boss** | `TIDE_PULL` | Kraken Ink-Heart |

---

## 7. World, Biomes, Seeded Chunks, Building, Teleportation & Time (`/tp`, `/tpbiome`, `/seed`, `/build`, `/mine`)

| Command | Aliases | Exact Options / Arguments | What It Does | Example |
| :--- | :--- | :--- | :--- | :--- |
| `/tp <x> <y> <z>` | `/teleport` | Three numbers (`X`, `Y`, `Z`) | Teleports you to exact 3D coordinates and refreshes terrain chunks. | `/tp 68 5 54` |
| `/tpbiome <biome>` | — | `hub`, `tinkertown`, `whisperwoods`, `desert`, `tundra`, `ashlands`, `harbor`, or `list` | Teleports you directly to that biome's arrival point. | `/tpbiome ashlands` |
| `/tphub` | `/home` | *(none)* | Returns immediately to Dawnlight Hub Plaza `(0, 2, 6)`. | `/tphub` |
| `/biome` | `/pos`, `/whereami` | *(none)* | Prints your current Biome, Region, and `(X, Y, Z)` coordinates. | `/biome` |
| `/seed [val\|random]` | — | *(none)* prints active seed · `<integer>` sets deterministic world seed · `random` rolls a fresh seed | Inspects or switches the procedural World Seed and isolates persistent chunk region storage per seed. | `/seed random` |
| `/build [tool\|off]` | — | `dig`, `raise`, `block`, `wall`, `torch`, `bed`, `portal`, or `off` | Toggles **`[Shift+B]` Build & Terraform Mode** directly to a chosen tool (or disables it cleanly). | `/build portal` |
| `/mine` | — | *(none)* | Harvests the nearest mineable ore vein within reach (same as pressing `[E]` beside a vein). | `/mine` |
| `/chunkinfo` | — | *(none)* | Prints current `24×24m` chunk `(cx, cz)`, `16×16` region file `(rx, rz)`, active/cached/dirty chunk counts, and explored Fog-of-War count. | `/chunkinfo` |
| `/time <val>` | — | `dawn` (`06:00`), `day` (`09:00`), `noon` (`12:00`), `dusk` (`18:30`), `night` (`23:00`), or any hour `0` – `23.9` | Sets the world time of day and updates sun/sky lighting. | `/time dusk` |
| `/weather <state> [duration_sec]` | — | `clear`, `overcast`, `rain`, `wind`, `snow`, `blood_tempest`, `ash_blizzard`, `astral_maelstrom`, `crisis`, or `status`; optional duration `10` – `3600` sec | Inspects or overrides dynamic weather and Weather Crisis events (defaults to each state's built-in duration if omitted). | `/weather blood_tempest` |

---

## 8. Escape Settings Page (`[Esc]` / `[O]`), Graphics, Chunks & Utility (`/settings`, `/resetchar`, `/preset`, `/render`, `/chunks`)

*(All of these can also be tuned live across the 6 tabs of the **`[Esc]` / `[O]` Pause & Settings Page**.)*

| Command | Aliases | Exact Options / Arguments | What It Does | Example |
| :--- | :--- | :--- | :--- | :--- |
| `/settings [reset]` | — | *(none)* prints active summary · `reset` restores factory defaults across every tab | Inspects or resets Display Mode, VSync, FPS Cap, Render Scale, Audio Volumes, Camera Distance/Bob, Shift-Lock, HUD overlays, and Safety settings. | `/settings reset` |
| `/resetchar` | `/respawn` | *(none)* | Safely respawns your character at your active Camp Bed or Dawnlight Hub bed (inventory preserved). | `/resetchar` |
| `/preset <name>` | — | `low_power`, `low_spark`, `balanced` *(8 GB normal)*, `effect`, `high_res`, `ultra` | Applies a complete Graphics, Particle, Chunk, and Power profile in one command. | `/preset high_res` |
| `/render <meters>` | — | `150` – `1200` | Sets Camera Render Distance (`camera.far`) and scales atmospheric fog density. | `/render 600` |
| `/chunks <radius>` | — | `1` (3×3), `2` (5×5, default), `3` (7×7), `4` (9×9), `5` (11×11), `6` (13×13) | Sets live `24×24m` Chunk Loading Radius and updates the 8 GB RAM chunk ring budget. | `/chunks 2` |
| `/particles <mode>` | — | `all`, `decreased`, `minimal`, `off` | Sets Minecraft-style particle density. | `/particles minimal` |
| `/fx <mode>` | `/effects` | `high_res` (pooled shockwave rings, HDR bloom & dynamic lights), `high` / `effect`, `balanced`, `low_spark` (subtle low-intensity sparks), `off` | Controls Special Effects intensity, bloom glow, pooled shockwave rings, and VFX scale. | `/fx high_res` |
| `/power <mode>` | — | `high` (Uncapped FPS), `balanced` (60 FPS), `low` (Low Power Mode: 30 FPS cap, shadows/fog/glow off) | Switches power/battery profile for laptops and low-spec devices. | `/power low` |
| `/sensitivity <mult>` | `/sens` | `0.1` – `3.0` (default `1.0`) | Sets Mouse Look Sensitivity multiplier. | `/sensitivity 1.4` |
| `/controller <subcmd>` | `/pad` | `status`, `reset`, `layout <default\|tactical\|bumperjumper\|soulslike>`, `vibration <on\|off\|0-100>`, `aimassist <off\|low\|standard\|strong>`, `invert <x\|y>` | Inspects or updates controller layout, vibration, aim assist, and axis inversion from chat (full remapping & deadzone sliders live in `[Esc]` / `[O]` Controller tab). | `/controller layout tactical` |
| `/fov <degrees>` | — | `60` – `110` (default `75`) | Sets Camera Field of View in degrees. | `/fov 90` |

---

## 9. Storyline, Race Favorability, Cutscenes, Missions & Achievements

| Command | Aliases | Exact Options / Arguments | What It Does | Example |
| :--- | :--- | :--- | :--- | :--- |
| `/favorability <race> <val>` | `/favor` | `<race>` = any of the 10 Races; `<val>` = `-35` (Distrusted) to `+35` (Honored) | Sets regional standing for that race, immediately changing merchant prices and NPC dialogue. | `/favorability Dragonborn 35` |
| `/banner <state>` | — | `on` / `true` / `1` **or** `off` / `false` / `0` | Grants and raises/lowers the Neutral Banner (locks trade prices to `1.0×`). | `/banner on` |
| `/cutscene <id>` | — | `prologue`, `awakening`, `tinkertown_arrival` | Replays any voiced cutscene with typewriter subtitles. | `/cutscene tinkertown_arrival` |
| `/mission <action>` | `/quest`, `/quests` | `list`, `track <id>`, **or** `complete <id>` | Lists missions, pins a mission to the HUD Active Quest Tracker & gold compass marker, or force-completes any Main or Side Mission ID below. | `/mission track act1_01` |
| `/achievement <id>` | `/ach` | `list`, any Achievement ID below, **or** `all` | Lists unlocked/total achievement progress, unlocks a specific achievement, or unlocks all 140 achievements at once. | `/achievement list` |
| `/save [slot]` | — | *(none)* = `manual` **or** `manual` / `auto` | Saves level, stats, gold, gear, materials, quests, achievements, skill tree, auras, race, position, **world seed**, and flushes all ZSTD **chunk region edits & Fog-of-War**. `manual` → `user://legends_of_taros_save.zstd`, `auto` → `user://taros_autosave.zstd`. | `/save` · `/save auto` |
| `/load [slot]` | `/continue` | *(none)* = most recent slot **or** `manual` / `auto` | Loads a save (default: most recent slot, matching Starter Menu CONTINUE) and restores its world seed, sculpted chunks, placed structures, respawn bed, and JourneyMap Fog-of-War. | `/load` · `/load manual` |

### How Quests Advance (No Commands Needed)
Each main quest has one objective, shown in the Journal `[J]` as **>> CURRENT QUEST … (x/n)**. Quests advance in order within each act:
- **Speak with \<NPC\> [E]**: talk to that NPC *while the quest is active* (talking earlier does not count).
- **Travel to \<Biome\>**: counts the first time you enter it, even if you went there earlier.
- **Defeat \<Species\> xN** / **Defeat N creatures in total**: kills made earlier count toward later quests.
- **One-off actions**: Torch `[B]` (or `/torch`), Journal `[J]`, Ping `[P]`, Shrine, Steam-Car, Ship, Parry `[F]`, Perfect Dodge `[Q]`, Duel, Torpor knockout, Brew, Forge, Waygates, Skill nodes `[N]`/`[K]`, Auras `[H]`/`[Shift+H]`, Level.
- **Soft gate:** Act II quests start counting only after all 40 Act I quests are done. Free roam stays open the whole time.
- Controller players: **Options/Start → Quick Actions** has Journal, Torch, Ping and Save buttons.
- `/mission complete <id>` still force-completes any quest for testing.

### All Valid Quest & Mission IDs (`/mission complete <id>`)
- **Act I — Pre-Tinkertown (40 Main Quests):** `act1_01` through `act1_40` *(must complete all 40 for Act II Storyline progression; Free Roam across all 11 biomes is always open!)*
- **Act II — The Gears of Tinkertown (40 Main Quests):** `act2_01` through `act2_40`
- **20 Optional Side Quests (Not required for story progression):** `sq_01` through `sq_20`
- *Legacy shortcuts also supported:* `m1_awaken`, `m2_arm`, `m3_tinkertown`, `m4_boss`, `sm_harbor`, `sm_forge`, `sm_banner`

### All 140 Achievements (`/achievement <id>` or `/achievement all`)
- **100 Dedicated Quest Achievements:** Every single Main Quest (`ach_act1_01`..`ach_act1_40`, `ach_act2_01`..`ach_act2_40`) and every Optional Side Quest (`ach_sq_01`..`ach_sq_20`) automatically unlocks its own dedicated Achievement on completion!
- **40 Minecraft-Style Action & Carrying Achievements:**
  - *Getting Started & Carrying Gear (10):* `taking_inventory` · `armed_and_ready` · `hooked_in` · `torchbearer` · `cartographer_ping` · `new_perspective` · `tinkerer_settings` · `story_reader` · `command_architect` · `neutral_envoy`
  - *Exploration, Biomes & Vehicles (10):* `tinkertown` · `into_the_woods` · `desert_nomad` · `frost_walker` · `ashland_voyager` · `harbor_explorer` · `globe_trotter` · `waygate_lord` · `sea_captain` · `road_baron`
  - *Combat, ARK Creatures & Dueling (12):* `first_blood` · `monster_hunter` · `perfect_dodge` · `shield_break` · `master_parry` · `tranquilizer` · `trophy_carrier` · `oni_slayer` · `serpent_tamer` · `apex_predator` · `duel_victor` · `duel_champion`
  - *Progression, Arcane Paths, Crafting & Sandbox (8):* `fate_sealed` · `alchemist_brew` · `forge_master` · `gem_hunter` · `level_5` · `level_10` · `social_butterfly` · `creative_wings`
