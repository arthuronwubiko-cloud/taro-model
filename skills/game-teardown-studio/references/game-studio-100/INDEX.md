<!-- Embedded sub skill. Paths below are relative to this folder (references/game-studio-100/). -->
# Game Studio 100

One hundred practical skills across five areas. Do not load everything. Route, then read only the reference file(s) you need.

## Router

| The user wants to... | Read |
|---|---|
| Design mechanics, loops, levels, balance, onboarding, playtests (skills 1-10, 51-60) | `references/design.md` |
| Pick an engine, structure code, physics, AI, saves, multiplayer, performance (11-22, 61-72) | `references/engine.md` |
| Model, UV, texture, rig, animate, script, or export from Blender (23-32, 73-82) | `references/blender.md` |
| Materials, lighting, render settings, shaders, post, LODs, baking, VFX (33-42, 83-92) | `references/rendering.md` |
| Art direction, 2D art, UI, audio, accessibility, scope, shipping, live ops (43-50, 93-100) | `references/production.md` |

Most requests touch 2-3 areas (e.g. "make a low-poly sword for my game" = Blender 23-25, 27, 32 + rendering 33). Combine only the skills that apply.

## Workflow

1. **Clarify the target in one pass**: engine/platform, 2D or 3D, art style, scope (jam, prototype, commercial). If the user gave none, assume a small 3D prototype in Godot or Three.js and say so.
2. **Choose skills by number**, state which you are applying (e.g. "Using 24, 25, 32").
3. **Produce something concrete**: code, a Blender Python script, a settings table, a checklist, or a design doc. Prefer files over advice.
4. **Verify against the skill's "Check" line** before declaring done.
5. **Recommend one path.** When options exist (engine, renderer, pipeline), compare only what matters for the user's case and give a single recommendation.

## Ground rules

- Scope small first: a playable core loop beats a polished plan.
- Performance budgets (triangles, draw calls, texture sizes, frame time) are set before art is made, not after.
- Never claim exact settings, API names, or version behavior from memory as certain. Engine and Blender APIs change between versions; state the version assumption and tell the user to confirm against current docs when it matters.
- Blender scripts in `scripts/` are untested against every version; run on a copy of the file.

## Bundled script

`scripts/blender_batch_export.py` - exports every selected/visible mesh collection to separate glTF (.glb) files with applied transforms. Run: `blender -b file.blend -P scripts/blender_batch_export.py -- /output/dir`
