# Legends of the Taros: The Day Has Come (*Legends of the Taros I*)

> **Current Version:** **`v1.7.1`** (`project.godot`, `export_presets.cfg`, dynamic title-screen footer `Legends of the Taros v1.7.1 (Godot 4.3)`) · [Latest Release](https://github.com/arthuronwubiko-cloud/taro-model/releases/latest) · [Live Portal](https://taro-model.vercel.app/install)

Original Victorian-occult 3D Action-RPG vertical slice built on **Godot 4.3 (GL Compatibility)** featuring dynamic 3-hit melee combos, telegraphed parries, Perfect Dodge i-frames, spell-weaving, Arcane Guard Shields, Boss AoE danger rings, OpenXR VR support, **44 Omni-Surface PBR presets**, and **Phase 2 / Wave 2** gameplay & visual systems — optimized for 8 GB normal laptops (Iris Plus / Apple M1, Retina HiDPI), High-Res dedicated GPUs, plug-and-play controllers, and mobile cross-play.

> **Standalone Guides:** [HOW_TO_INSTALL.md](HOW_TO_INSTALL.md) (Windows, macOS & Top-10 Gaming Linux Distros) · [DOWNLOAD_GUIDE.md](DOWNLOAD_GUIDE.md) (Quick Sheet) · [HOW_TO_PLAY.md](HOW_TO_PLAY.md) (Controls, 30 Paths, Forging, Aura & Skill Tree) · [WIKI_COMMANDS.md](WIKI_COMMANDS.md) (All Console & Compass Commands) · [CHANGELOG.md](CHANGELOG.md)

## Runtime Architecture & Asset Inventory (`v1.7.1`)
- **100 runtime `.gd` scripts** under `scripts/`: `core/` (`11`), `data/` (`4`), `entities/` (`11`), `main.gd` (`1`), `rendering/` (`6`), `systems/` (`34`), `ui/` (`26`), `world/` (`7`).
- **12 GL Compatibility-safe `.gdshader` files** under `assets/shaders/`, anchored by `omni_surface_master.gdshader` and `omni_fluid_energy.gdshader`.
- **`OmniSurfaceLibrary` (`scripts/rendering/omni_surface_library.gd`):** **44 calibrated domain presets** across `6` matrices (`characters`, `creatures`, `nature`, `architecture`, `machinery`, `vfx_fluid`) wired to all **32 seamless 512×512 PBR+ORM profiles** (`96/96` PNGs: Albedo, `+Y` Normal, packed `R=AO / G=Roughness / B=Metallic` ORM), applied across world terrain, Dawnlight architecture, smeltery, Create mill/conveyor, aqueduct, wilderness landmarks, dynamic weather wetness, enemies, and weapons.
- **3D & Licensed Assets:** `145` Manifest GLBs + `40` Studio GLBs + `177` verified commercial-safe third-party asset records ([`LEGAL_AND_ATTRIBUTION.md`](LEGAL_AND_ATTRIBUTION.md)).
- **45 automated test suites** (`254` tests, `7,172` assertions) plus `taros_test_harness` and CI verification tools (`149` `.gd` files total in `lotm_vertical_slice/`).

## Major Systems (Through `v1.7.1`)
- **Startup, World Creation & Loading UI:** Java-inspired title/world-select UI with dynamic version footer, live 3D character creator (`26` adult character variants: `18` Quaternius CC0 + `8` Vault Models CC-BY 4.0, plus 14 faces, 14 skin tones, 12 hairstyles, 14 eye colors, 10 features, 8 builds, 10 coat palettes, 8 headgear, cultural identity, profession & bloodline roll), seeded world creation, and compass loading screen.
- **World, Architecture & Narrative:** Dawnlight Town dry plateau (`19/19` buildings above water), **Dawnspire Arcane Academy & Great Hall**, **Taros Adventurers' & Ascendants' Guildhall**, Cathedral & Blackthorn Watch-House, **6 natural caves**, **Odyssey Sanctuary**, **12 wilderness biome landmarks**, `12` far towns, `19` Astral Waygates, `15` Pathway Shrines, `6`-volume playable saga (`80` Main + `20` Side Quests, `140` Achievements), and branching NPC dialogue with dialogue camera framing.
- **Combat, Creatures & Motion:** `34` non-chibi creature species + `4` `Shiny!` variants + `3` anti-cheese bosses + Taros Soul Orbs; `54` authored weapon motion profiles & `25+` CC0 weapons + 3D grapple hook; **Epic Fight** weapon-class lunge/torso/squash-stretch choreography; **CombatJuiceVFX** (damage/CRIT/PARRY/STAGGER popups, spark bursts, shockwave & danger rings, lock-on reticle, Shiny! sparkles); local micro hit-stop.
- **Crafting, Kinetics, Survival & VR:** Zero-level-lock **ARK / S+ / CS / CKF** crafting & shelter building with **drag-and-drop bag ↔ workstation storage** and `A–Z`/`Qty` sort; **Modular Smeltery** (live molten pour & embers); **Create Kinetics** mill & animated brass/copper conveyor; **Thermodynamics & Aqueduct** scrolling foam water flow; **Food, Perfumes & System Stat Sheet v4.2**; **Meditation & Cultivation**; **6 Starting Jobs**, **36 Profession Items**, **5-Tier Villager Trades**; **4-Tier Sailing Boats & 9 Mystic Fruits**; **Minecraft 20-min Day/Night, Beds & Insomnia**; **Real-Human Voices** (interaction-only + custom drop-in packs); **OpenXR VR** runtime support.
- **HUD & Onboarding:** `16` procedural vector HUD icons (`HudIconPainter`), animated modal transitions, hotbar bounce & reactive HP/MP/ST pulse, low-HP vignette, non-blocking Ascension Ready banner, high-contrast outlined compass bar, Radial Quick Wheel, JourneyMap standard-color minimap, Arcane Spyglass, Creature Finder, Colorblind Accessibility modes, and Valorant/Apex-inspired gated tutorial mode.

## How to Run from Source (macOS / Windows / Linux)
1. Open **Godot 4.3+** (Standard edition).
2. Click **Import** → select `lotm_vertical_slice/project.godot`.
3. Press **Play (`F5`)**.

## Verified Controls (Collision-Free `v1.7.1` Layout)
- **Hotbar & Fruit Skills:** **`1`–`4`** (or Mouse Wheel, `L1`/`R1` on controller) · **`5`–`7`** fallback or **`Shift+1 / Shift+2 / Shift+3`** for Mystic Fruit skills
- **Movement & Camera:** **`WASD`** Move · **`Shift`** Sprint · **`Ctrl`** Crouch (`Ctrl+Space` Bullet Jump) · **`Space`** Jump (double-tap to Fly in Creative) · **`Left Alt`** Shift-Lock · **`F5`** Cycle Camera Perspective (1st / 3rd Back / 3rd Front)
- **Combat & Motion:** **`LMB`** Attack / Shoot / Grapple / Build · **`Hold RMB`** ADS / Aim-Glide / Dismantle · **`Z` / `X` / `Shift+C`** Mastery Skills · **`F`** Parry (`0.16s` Critical window) · **`Q`** Perfect Dodge (`0.35s` i-frames) · **`L` / Middle-Click** Target Lock-On · **`Shift+R`** Toggle Combat Stance
- **Aura, Meditation & Bloodline:** **`H`** Armament Aura · **`Shift+H`** Observation Aura · **`V`** Meditation / Cultivation · **`Shift+V`** Bloodline Racial Ability
- **World, Building & Utility:** **`E`** Interact (NPCs, Stations, Vehicles, Mounts, Beds, Shrines, Ores) · **`B`** Handheld Torch (also `/torch`) · **`Shift+B`** Build & Terraform Mode (`[` / `]` cycle tools) · **`R`** Lift Workstation · **`Y`** Place Carried Workstation · **`G`** Astral Blink · **`U`** Personal Anchor (max 2) · **`P`** 3D Ping
- **Menus & Tools:** **`Tab`** Radial Quick Wheel · **`C`** System Stat Sheet v4.2 · **`I`** Workshop & Shelter Crafting · **`N` / `K`** Constellation Skill Tree · **`M`** JourneyMap / Fast Travel / Save & Load · **`J`** Story Journal · **`O` / `Esc`** Pause & 6-Tab Settings · **`T`** Java Chat · **`/`** Command Console · **`F1`** Controls Legend · **`F4` / `.`** Arcane Spyglass · **`F6`** Creature Finder

## Saving & Continue
- **Autosave:** after every completed quest (at most once every 20 s) to `user://taros_autosave.zstd`.
- **Manual save:** `M` → **Save**, Radial Wheel / Quick Actions → **Save**, or `/save`. Stored in `user://legends_of_taros_save.zstd`.
- **Continue:** the Starter Menu's **CONTINUE** button (or `/load`) loads the most recent of the two slots (`/load manual` or `/load auto` picks a specific one).
- **Saved state:** level, stats, gold, gems, weapons/hooks/armor and materials, active hotbar slot, quests, achievements, skill tree points and unlocked nodes, Armament/Observation aura stages, discovered Astral Waygates, personal anchors, world seed, ZSTD `16×16` chunk region edits & Fog-of-War, world time & discovered regions, cosmetic appearance, bloodline race, position, respawn bed, and duel wins.

## Automatic Controller & Touch Support (PS5 DualSense · Xbox · Mobile)
Plug in via USB or pair via Bluetooth — works automatically with **17 remappable actions**, **4 presets** (*Default*, *Tactical*, *Bumper Jumper*, *Souls-like*), independent X/Y/ADS sensitivity, Invert X/Y, radial deadzones, response curves, Southpaw, Flip Bumpers & Triggers, Aim Assist, Vibration, and Auto/Xbox/PS/Nintendo glyphs in **`[Esc]` / `[O]` → Controller** (or `/controller`). Mobile touch controls activate automatically on touch exports.

## Developer Checks (`v1.7.1`)
- **Headless Godot 4.3 suite (`45` suites, `254` tests, `7,172` assertions):** inside `lotm_vertical_slice/`, run `godot --headless --import`, then `godot --headless -s res://tests/run_tests.gd -- --junit=res://tests/junit-report.xml`. See [`tests/README.md`](tests/README.md) for Docker & filter flags.
- **Engine ERROR gate:** `python3 -B lotm_vertical_slice/tools/check_godot_errors.py --log import.log --log test.log --baseline lotm_vertical_slice/tests/error_baseline.json --require-summary` (`max_total: 4` allowlisted headless `Label3D` dummy-renderer lines).
- **Repo-root CI gates:** `npm run verify`, `npm run verify:assets`, `npm run test:ci`, `npm run verify:release`, `npm run test:packager`.
- **Workflows:** [godot-check.yml](../.github/workflows/godot-check.yml) and [release.yml](../.github/workflows/release.yml) (versioned releases + Node 22 staging uploader + platform-filtered manifest checks + automatic Vercel site sync).

See [LEGAL_AND_ATTRIBUTION.md](LEGAL_AND_ATTRIBUTION.md) and [docs/legal/THIRD_PARTY_ASSET_LICENSE_REGISTER.md](docs/legal/THIRD_PARTY_ASSET_LICENSE_REGISTER.md) for IP and license details.
