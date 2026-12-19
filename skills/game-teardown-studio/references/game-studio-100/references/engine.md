# Engine and programming (skills 11-22)

11. **Engine selection** - Godot: small/2D/open source, light. Unity: broad mobile/indie ecosystem, C#. Unreal: high-end 3D, C++/Blueprints. Three.js/Babylon: browser. Roblox: social, built-in multiplayer. Recommend one based on platform, team skill, and art ambition. Check: justified in 3 lines.
12. **Architecture** - Composition over deep inheritance; state machines for characters and UI; ECS only when entity counts demand it. Check: adding a feature does not edit five files.
13. **Game loop and timestep** - Fixed timestep for physics, variable for rendering, delta-time everywhere. Check: behavior is the same at 30 and 144 fps.
14. **Input** - Abstract actions from devices, support rebinding, buffer inputs, add coyote time for platformers. Check: gamepad and keyboard both work.
15. **Physics and collision** - Use simple colliders, layers/masks, continuous detection for fast objects, avoid scaling colliders non-uniformly. Check: no tunneling at max speed.
16. **Character controller** - Separate input, movement, and animation; tune acceleration, gravity, jump curves as data. Check: values live in one tweakable resource.
17. **AI** - Finite state machines first, behavior trees for complexity, navmesh/A* for pathing, add reaction delay so enemies feel fair. Check: AI is readable and beatable.
18. **Save/load** - Serialize plain data (JSON/binary), version the format, never save engine objects directly. Check: old saves load after an update.
19. **Multiplayer basics** - Server-authoritative for anything cheat-sensitive, client prediction for responsiveness, send inputs not positions. Check: works under 150 ms simulated latency.
20. **Profiling and optimization** - Measure first (frame time, CPU vs GPU), fix the worst bottleneck, re-measure. Check: before/after numbers recorded.
21. **Pooling and memory** - Pool bullets/particles/enemies, avoid per-frame allocations, unload unused assets. Check: no GC spikes in a 10-minute session.
22. **Build, version control, CI** - Git with LFS for binaries, one scene per designer to avoid merge conflicts, automated builds. Check: a fresh clone builds with one command.

## Extended (61-72)

61. **Events and messaging** - Signals/observer or an event bus to decouple systems; unsubscribe on destroy. Check: UI works without direct references to gameplay objects.
62. **Data-driven design** - Stats, items, and levels in resources/tables/JSON, not code. Check: designers rebalance without a rebuild.
63. **Scene loading and streaming** - Async load, additive scenes, loading screens that hide hitches. Check: no frame freeze on transition.
64. **In-engine animation systems** - Animation state machines, blend trees, root motion decisions, runtime IK, animation events. Check: transitions have no foot sliding or pops.
65. **Audio integration** - Buses, mixers, spatial audio, FMOD/Wwise when budget allows. Check: music ducks under dialogue.
66. **Procedural generation code** - Noise (Perlin/Simplex), BSP, cellular automata, wave function collapse, seeded RNG. Check: same seed gives identical output.
67. **Debug tools** - In-game console, cheats, gizmos, FPS overlay, stripped from release. Check: any state can be reached in under 10 seconds for testing.
68. **Automated testing** - Unit-test pure logic, smoke-test scenes, deterministic replays. Check: CI fails on a broken build.
69. **Platform targeting** - Mobile (thermal, touch, memory), console (certification), web (download size, WASM), PC (settings menus). Check: tested on the weakest target hardware.
70. **Scripting and modding** - Expose data and a safe scripting layer (Lua, GDScript, JSON mods). Check: a mod cannot crash the base game.
71. **Security and anti-cheat** - Never trust the client, validate server-side, obfuscate secrets poorly stored in builds. Check: tampered client values are rejected.
72. **Localization** - External string tables, no concatenated sentences, fonts with full glyph coverage, RTL support when needed. Check: pseudo-localized build shows no clipped text.
