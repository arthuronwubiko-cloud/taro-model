# Changelog

## Unreleased — Full Code Audit Remediation & P0–P4 Upgrades
Checked via exhaustive static GDScript checks (syntax, type inference, bracket balance, symbol wiring, originality scan). Run `godot --headless --import` and `godot --headless -s res://tests/run_tests.gd` on target hardware for live engine verification.

### Crash & Godot 4.3 Compiler Fixes (P0)
- **OS TTS Audio Flag:** Enabled `audio/general/text_to_speech=true` in `project.godot` so cutscene/NPC spoken voices work on macOS, Windows, and Linux.
- **Typed Arrays & Variant Inference:** Replaced untyped `:=` inferences and `Dictionary(...)` constructor casts in `dialogue_and_voice_system.gd`, `player_controller.gd`, `command_system.gd`, `hud_controller.gd`, `enemy_ai.gd`, `combat_and_crafting.gd`, and `story_and_faction_system.gd` with explicit Godot 4.3 types and `is Dictionary`/`is Array` runtime guards.
- **Skill tree:** `SkillTreeSystem.has_node()` overrode Godot's built-in `Node.has_node()`, which stops the script from compiling in Godot 4. It is now `has_skill()`.

### Combat, Creatures & Quest Logic Fixes (P1)
- **Production Hardening:** Added host-authoritative multiplayer validation, room-code handshake, local-only plaintext transport, save migrations with atomic backups/recovery, terrain LOD budgets, combat hit-stop/camera/audio feedback, deterministic balance validation, accessibility controls, opt-in local diagnostics, and tagged-release signing gates.
- **Polished 30-Minute Core Loop:** Added a guided first-session flow from Shrine awakening to weapon acquisition, combat practice, a tuned Trial Mossback encounter, and a permanent Vanguard/Grapple/Arcane upgrade choice with save/restore support.
- **Weapon-Specific Joint Articulation:** Added 54 authored weapon motion profiles with distinct timing, stance, reach, strike path, and recovery; player attacks now use shoulder/hip/head/weapon joints and resolve melee impact at the animation's strike point.
- **Organic Creature Motion:** Added archetype-aware gait, idle breathing, head tracking, attack wind-up/follow-through, and hit recoil for all creature rigs.
- **Enemy Stability & Mechanics:** Added terrain/ocean floor clamping (`_clamp_to_world_floor`) to prevent dormant or spawned creatures from falling into the void; added 95m leash reset and respawn stat reset; gated `provoked` on aggro/duel state; implemented all 6 missing signature mechanics (`SPIRIT_DASH`, `PACK_HOWL`, `RAZOR_SLASH`, `SAND_BURST`, `SONIC_SCREECH`, `ALPHA_SLAM`); unified `/summon` kills with quest/XP/drop rewards (`register_enemy_defeat_handler`).
- **Declarative Stat Pools & Anti-Respec Exploit:** Replaced incremental stat mutations in `ProgressionSystem`, `SkillTreeSystem`, `CombatAndCraftingSystem`, and `CommandSystem` with declarative pool recomputation (`recompute_derived_pools`, `sync_progression_bonuses`, `sync_armor_bonus`).
- **All 45 Skill Tree Nodes & 7 Bloodline Abilities Wired:** Connected remaining Combat (`c_*`), Grapple (`g_*`), Waypoint (`w_*`), Arcane (`p_*`), and Aura (`a_*`) getters plus racial passives/actives (`HUMAN` XP multiplier & stamina reset, `SYLVAN_ELF` speed & parry window, `IRONFORGE_DWARF` DR & forge bonus, `SPIRIT_KIN` evasion phase, `DRAGONBORN` cone breath & scale armor, `ABYSSAL_FIEND` lifesteal, `MERMEN` speed surge) and controller invert-Y & directional stick dodge.
- **Saving & Continue:** Expanded `SaveManager` to persist and restore cosmetic appearance (`appearance_state`), discovered Astral Waygates and personal anchors, world time of day and discovered regions, active hotbar slot validation, Observation Aura signals, armor bonuses, and skill tree derived pools.

### UI, Accessibility & Performance (P2)
- **Map Waygate Clickability Fix:** Removed `_refresh_modal_labels()` (and its per-frame button rebuild) from `HUDController._process`; throttled coordinate text updates to `0.25s` and rebuilt Waygate buttons cleanly on modal open, discovery, anchor placement, and load.
- **Accessibility & Controller/Mobile UX:** Added `ScrollContainer` wrappers on Stats & Merchant modals, expanded controller Quick Actions (`Skill Tree`, `Settings`), recursive initial focus (`_focus_first_control`), WCAG high-contrast `Button` focus/disabled theme styles, live Quest Tracker + Aura HUD status line, Settings widget sync, `BtnInteract` mobile button, and `trigger_mobile_action`.
- **Low-Spec Intel Mac Performance:** Converted VFX bursts to zero-allocation pooled timers and reusable materials (`LowSpecMemoryAndHDDOptimizer.activate_pooled_vfx`), cached shared terrain materials & procedural prop meshes (`WorldManager`), throttled survival signal emissions until `survival_active`, and debounced `settings_system.gd` disk saves.

### Security, Originality, CI & Exports (P4)
- **Multiplayer RPC Security & IP Cleanup:** Validated sender peer ID and bounded/sanitized snapshot fields in `OnlineCrossplayAndMobileSystem.receive_remote_player_snapshot`; standardized pathway constants to `ARCANE_PATHWAYS` and scrubbed remaining legacy third-party IP terminology across scripts, CI scan, and docs.
- **Standalone Releases & Tests:** Added self-contained `.exe` (embedded `.pck`), macOS Universal `.dmg` (`hdiutil` on `macos-latest`), and Linux `.tar.gz` (`"Linux"` preset) automation in `.github/workflows/release.yml` so players need zero separate Godot install; expanded `tests/run_tests.gd` with `_test_controller_config` and `_test_base_hp_is_100`.

### Controller Settings Suite & 100-HP Baseline
- **Industry-Standard Controller Menu (`ControllerConfig`):** Added 17 remappable gameplay actions (press-to-bind with auto-swap and reserved pause/map buttons), 4 layout presets (`Default`, `Tactical`, `Bumper Jumper`, `Souls-like`), independent X/Y look & ADS sensitivity, Invert X/Y, scaled radial inner/outer deadzones, `Linear`/`Dynamic`/`Exponential` response curves, trigger threshold, Southpaw stick swap, Flip Bumpers & Triggers, Toggle/Hold Sprint/Crouch/Aim, Aim Assist (`Off`..`Strong`), scaled vibration/rumble (`pad_rumble` + Test Vibration), Auto/Xbox/PlayStation/Nintendo glyphs, and `/controller` slash command.
- **100-HP Starting Baseline:** Tuned `ProgressionSystem.BASE_MAX_HP = 100.0` (`+5 HP/lv`, `+1/Strength`, `+0.5/Stamina`), proportional race bonuses (`-10..+35`), 14 armor HP bonuses (`+10..+150`), *Forged Bastion* (`+40 HP`), *Ritual Savant* heal (`+35 HP`), *Abyssal Fiend* heal (`25 HP`), and all 30 creature base damages (`6..33`, `0.0065` level scaling).

### World Expansion, Endless Chunk Streaming & ZSTD Region Persistence (PR #6)
- **Continent-Scale Realm & Endless `24×24m` Chunks:** Expanded `WorldManager` to a `2000m` globe-wrap across **11 biomes** and **12 far towns** with `FastNoiseLite` seeded procedural terrain, cross-chunk border stitching, ore veins, and lookahead ring-buffered chunk loading (`LowSpecMemoryAndHDDOptimizer`).
- **`ChunkRegionStore` & `[B]` Build Mode:** Added batched `16×16` ZSTD chunk region persistence (`r.<rx>.<rz>.zstd`), `[M]` JourneyMap Fog-of-War exploration tracking, `[B]` terrain sculpting (`Dig`/`Raise`) and structure placement (`Stone Block`, `Stone Wall`, `Torch`, `Camp Bed`, `Astral Portal`), `/seed`, `/build`, `/mine`, and `/chunkinfo`.

### Tabbed `[Esc]` Pause & Settings Page & Safety Moderation (PR #7)
- **6-Tab Settings & Pause Overlay:** Added unified `[Esc]` / `[O]` Pause & Settings overlay (`General`, `Video`, `Audio`, `Controller`, `Session & Safety`, `Controls`) with Display Mode, VSync, FPS cap, 3D Render Resolution Scale, Brightness/Gamma, Audio sliders, Safe Chat profanity filter, Streamer Privacy Mode, Join Policy, Mute/Block/Kick roster, and `user://moderation_reports.log`.

### Skeletal Articulation, Option A `.glb` Pipeline, UI/Camera Polish & Native macOS Signing (PR #8)
- **Vertex-Weighted `Skeleton3D` Rigs & IK:** Replaced disconnected primitive character/creature meshes with vertex-weighted `Skeleton3D` + `Skin` + `ArrayMesh` rigs (`HumanoidRig`, `CreatureRig`) and manual-advance `AnimationPlayer` + `AnimationTree` (`HumanoidAnimator`, 21 clips, analytical 2-bone Foot IK, and distributed spine/neck/head Look-At).
- **Option A External `.glb` Drop-In Pipeline:** Added Mixamo/UE5/Rigify bone aliasing, nested `Skeleton3D` track prefix resolution, shared `res://assets/models/animations/humanoid.glb` clip overriding, `material_overlay` armament/telegraph shaders, and `lotm_vertical_slice/assets/models/README.md`.
- **HiDPI, HUD & Camera/Mouse Tuning:** Enabled HiDPI `expand` viewport scaling, docked non-overlapping HP/Stamina/Spirituality bars, ADS-scaling reticle, `Camera Shoulder Offset`, `ADS Mouse Sensitivity`, `Mouse Smoothing`, `Invert Mouse X`, and `Reset Camera & Mouse to Defaults`.
- **Native macOS Codesigning (`macos-latest`):** Moved macOS `--deep` + runtime entitlements `codesign`, `codesign --verify --deep --strict`, `ditto` zip, and `hdiutil` `.dmg` creation onto a native `macos-latest` runner in `.github/workflows/release.yml`.

