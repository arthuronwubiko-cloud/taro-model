---
name: roblox-first-sea-oss-stack
description: Complete 76-repository Roblox Studio (Luau / Rojo) open-source architecture, Blender-free SDF/Batch-EditableMesh 3D Zoan modeling stack, VFX/audio library index, RBAC admin/profiling tooling, and strict First Sea (+ Sea 2/3 Horizon) scope rules. Load whenever auditing, scaffolding, modeling, networking, or coding Roblox Studio Luau systems.
---
# Roblox Unified First Sea (+ Sea 2/3 Horizon) — 76-Repo Open-Source Stack

## 1. Strict Engine & Scope Guardrails

- **Platform Boundary:** Apply these libraries and patterns **strictly to the Roblox Studio (`Luau` / `Rojo`) version**. Ignore and leave untouched any non-Roblox engine files (such as Godot `.gd`, `.tscn`, `.gdshader`, or Python scripts).
- **Primary Target & Expansion Horizon:** Active build target is **First Sea (`Place 1: Unified Horizon`, `Lv 1 – 1,850`, 21 Permanent Organic Islands `#0–#20` + 6 Vaulted 20-Day Timed Phenomena `#21–#26`)**, with **Second Sea (`Place 2: The Fog-Shattered Archipelago`, `Lv 1,850–3,250`)** and **Third Sea (`Place 3: The Astral Rim & Abyssal Crown`, `Lv 3,250–4,650`)** wired cleanly into `ProfileSchema_v2`, `SeaRouterService`, `MasteryConfig`, `CombatStyleRegistry`, `RaceRegistry`, and `#20`'s preview chamber.
- **Hard Gameplay Exclusions Across All Seas:**
  - **No Creatures / Animals / Sea Monsters:** Hostile combatants on land and at sea are strictly **Humanoid NPCs** (`4 escalating mob tiers + 1 Player-Parity Apex Boss` per progression island, plus Humanoid Privateer/Ghost-Marionette ship crews at sea; Hubs `#0`, `Sea2_00`, `Sea3_00`, and `#21 Floating Bazaar` remain peaceful Safe Zones).
  - **No 5-Island Microchip Raids:** Advancements, Race evolutions, and Sea 2/3 Fruit Awakenings run through open-world Acting Principles and instanced Pocket-Arena Trial Crucibles.
  - **No Human Voice Tracks, Spoken Dialogue, Battle Yells, or Vocal Grunts:** Route the entire audio budget into a 3-layer non-vocal procedural Spatial Foley & Combat SFX graph (`AudioPlayer -> Wire -> AudioEmitter -> AudioListener`).
  - **No Taming, Farming, HarvestCraft, Multi-Tier Grapple Crafting, Global Auto-Caves, or Normal-Player `/` Chat Commands** (lock developer consoles, `Iris` ImGui inspectors, LiveOps flags, & Sequence 0 strictly behind server-authoritative RBAC `AdminWhitelist`).
  - **Strict Loadout Exclusivity:** Max **1 Active Devil Fruit** (`Slot [2]`) and **1 Active Pathway** (`Slot [4]`) equipped per player at any time (including *Dark `Yami`*). Eating/rolling overwrites the active slot while archiving prior Mastery & Per-Move Proficiency in `ProfileStore`.
  - **Exact Economy Nomenclature:** Primary Quest/Ship/Vendor currency = **`Verits` (`V|`)**; Secondary Boss/Phenomenon/Relic/Ritual currency = **`Tarots` (`𝕋`)** (migrate/purge any legacy `"Carrots"` strings/keys/codes such as `"CARROTS500"` -> `"TAROTS500"`); Live PvP/Naval/Boss Leaderboard = **`Aura`**.
- **Interactive Checkpoint Rule:** Always inspect `wally.toml`, `pesde.toml`, `rokit.toml`, `default.project.json`, and existing workspace folders at **Checkpoint 1** and confirm which existing weapons, scripts, and OSS packages to **Keep, Install, Upgrade, or Skip** before adding dependencies.

## 2. Complete 76-Repository Open-Source Manifest

### Sync, MCP Bridges, Standalone Runtimes & Toolchain (1–15)
1. **Rojo** — https://github.com/rojo-rbx/rojo
2. **Argon** — https://github.com/argon-rbx/argon
3. **Roblox Studio Rust MCP Server (Reference)** — https://github.com/Roblox/studio-rust-mcp-server
4. **Community Studio Rust MCP Fork** — https://github.com/kevinswint/roblox-studio-rust-mcp-server
5. **Roblox Luau Agent Suite** — https://github.com/nonlooped/roblox-suite
6. **Wally** — https://github.com/UpliftGames/wally
7. **pesde** — https://github.com/pesde-pkg/pesde
8. **Rokit** — https://github.com/rojo-rbx/rokit
9. **Luau-LSP** — https://github.com/JohnnyMorganz/luau-lsp
10. **Selene** — https://github.com/Kampfkarren/selene
11. **StyLua** — https://github.com/JohnnyMorganz/StyLua
12. **darklua** (AST bundler & constant folding) — https://github.com/seaofvoices/darklua
13. **Lune** (Rust standalone Luau automation runtime) — https://github.com/lune-org/lune
14. **Lute** (Official Luau standalone runtime) — https://github.com/luau-lang/lute
15. **jest-lua** (Unit specs for 3-Layer Split Scaling, Gacha Pity & Economy math) — https://github.com/jsdotlua/jest-lua

### DataStores, Async Promises, Session-Locked Escrow & Schema Sanitizers (16–23)
16. **ProfileStore** — https://github.com/MadStudioRoblox/ProfileStore
17. **ProfileService** — https://github.com/MadStudioRoblox/ProfileService
18. **Lyra** (`txAsync` 2PC trade escrow & migrations) — https://github.com/paradoxum-games/lyra
19. **Lapis** — https://github.com/nezuo/lapis
20. **Replica** — https://github.com/MadStudioRoblox/Replica
21. **Sera** — https://github.com/MadStudioRoblox/Sera
22. **t (Runtime Typechecker)** — https://github.com/osyrisrblx/t
23. **roblox-lua-promise** — https://github.com/evaera/roblox-lua-promise

### Swept-Volume Hitboxes, Ballistics, ECS & Binary Buffer Networking (24–32)
24. **ShapecastHitbox** — https://github.com/TeamSwordphin/ShapecastHitbox
25. **RaycastHitboxV4** — https://github.com/Swordphin/raycastHitboxRbxl
26. **FastCast2** — https://github.com/weenachuangkud/fastcast2
27. **Blink** — https://github.com/1Axen/blink
28. **Zap** — https://github.com/red-blox/zap
29. **ByteNet** — https://github.com/ffrostfall/ByteNet
30. **Squash** — https://github.com/Data-Oriented-House/Squash
31. **Jecs** — https://github.com/Ukendio/jecs
32. **ECR** — https://github.com/centau/ecr

### Humanoid Pathfinding, Spatial Volumes, Splines, Pooling & Admin Profiling (33–40)
33. **SimplePath** — https://github.com/grayzcale/simplepath
34. **NavPathX** — https://github.com/elcapykkzxd/NavPathX
35. **ZonePlus** — https://github.com/1ForeverHD/ZonePlus
36. **PartCache (Strict Luau Fork)** — https://github.com/cg955gtr/PartCache
37. **Luau-Catmull-Rom-Spline** — https://github.com/Kvil-git/Luau-Catmull-Rom-Spline
38. **Matter ECS** — https://github.com/matter-ecs/matter
39. **Jabby** — https://github.com/alicesaidhi/jabby
40. **Iris** (RBAC-gated ImGui live combat/telemetry overlay) — https://github.com/SirMallard/Iris

### Blender-Free SDF / `EditableMesh` 3D Zoans, Spring-Bones, IK & Verlet Rope (41–48)
41. **SDF Procedural Toolkit** (SDF `MeshPart` beast sculpting without Blender) — https://github.com/MrChickenRocket/sdf-procedural-toolkit
42. **geometry3luau** (`EditableMesh` Logia weapons) — https://github.com/gradientspace/geometry3luau
43. **SmartBone 2** (Zoan wings, tails, manes, cloaks) — https://github.com/smartbone-org/SmartBone-2
44. **Rbx-CCDIK** (heavy Zoan foot/limb IK) — https://github.com/datlass/Rbx-CCDIK
45. **Scenario `AnimIK.luau`** (quadruped/biped step arcs) — https://github.com/scenario-labs/skills
46. **Bézier** (*Azure Dragon* & *Serpent* sky-coils) — https://github.com/bstummer/bezier
47. **ProceduralAnimator** (armor plate morph-in) — https://github.com/RAMPAGELLC/ProceduralAnimator
48. **polr-roblox** (`src/sim` 120 Hz Verlet grapple cable) — https://github.com/cyanidesayonara/polr-roblox

### Procedural Combat VFX, Flipbook Slashes, Octree Voxel Craters & Spatial Foley (49–62)
49. **EasyVFX** (45+ combat/crater presets) — https://github.com/VuxSussy/EasyVFX
50. **roclicks `roblox-vfx`** (`Shapes.luau`, `Emit.luau`, & `1.0s` Zoan claw flipbooks) — https://github.com/zriptic/roclicks-skills
51. **Shatterbox** (`StreamingEnabled`-safe Octree voxel craters) — https://github.com/azavier-a/Shatterbox
52. **Lightning-Beams** — https://github.com/SamyBlue/Lightning-Beams
53. **TweenPlus** (Oklab Tri-Tag color blending) — https://github.com/AlexanderLindholt/TweenPlus
54. **Motion** (cubic-Bézier impact curves) — https://github.com/useraoli/Motion
55. **BoatTween** — https://github.com/boatbomber/BoatTween
56. **vfx-lib** — https://github.com/ShakAsante/vfx-lib
57. **RbxCameraShaker** — https://github.com/Sleitnick/RbxCameraShaker
58. **WindShake** (3/day Wild Fruit Trees) — https://github.com/boatbomber/WindShake
59. **Scenario `VfxAudit.luau`** (`<=100/s` mobile / `<=400/s` desktop caps) — https://github.com/scenario-labs/skills
60. **Scenario `AudioAudit.luau`** (spatial foley graph) — https://github.com/scenario-labs/skills
61. **RbxUtil** — https://github.com/Sleitnick/RbxUtil
62. **Janitor** — https://github.com/howmanysmall/Janitor

### Reactive UI, UI Storybooks, `ViewportCanvas` JourneyMap, Hotbar & RBAC Admin Console (63–76)
63. **React-Luau** — https://github.com/Roblox/react-luau
64. **Fusion** — https://github.com/dphfox/Fusion
65. **Vide** — https://github.com/centau/vide
66. **Fluid** — https://github.com/ffrostfall/fluid
67. **OnyxUI** — https://github.com/loneka/onyx-ui
68. **Charm** — https://github.com/littensy/charm
69. **Ripple** — https://github.com/littensy/ripple
70. **Satchel** — https://github.com/ryanlua/satchel
71. **TopbarPlus** — https://github.com/1ForeverHD/TopbarPlus
72. **ViewportCanvas** (greedy-meshed `JourneyMap` coastlines) — https://github.com/boatbomber/ViewportCanvas
73. **NevermoreEngine** (`Octree` wild fruits, Party Duo-Resonance, & `135-stud` Presence Suppression) — https://github.com/Quenty/NevermoreEngine
74. **Conch** *(or **Cmdr** https://github.com/evaera/Cmdr — RBAC `AdminWhitelist`-only)* — https://github.com/alicesaidhi/conch
75. **Flipbook** (UI storybook previewer) — https://github.com/flipbook-labs/flipbook
76. **UI Labs** (reactive UI component workbench) — https://github.com/PepeElToro41/ui-labs