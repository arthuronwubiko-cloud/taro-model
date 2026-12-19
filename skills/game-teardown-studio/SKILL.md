---
name: game-teardown-studio
description: Tear down existing games to find what makes them work, rank key features, and plan how to integrate them into the user's own game without copying; fix sloppy game UI/UX ("deslop"); and build Blender 3D assets like a human professional using web references, including turning a description into a model plan and building it with Blender scripts (props, humans, creatures, organic shapes, weapons, tools). Bundles the game-studio-100 playbook as a sub skill. Use whenever the user mentions reverse engineering or analyzing a game, game teardown, "what makes X fun", borrowing mechanics, "make my game like X", improving game UI/UX or HUD, generic or AI-looking game UI, modeling in Blender, 3D characters, human or creature base meshes, monsters, weapons, tools, or auto-modeling from a description, even if they never say "teardown".
---

# Game Teardown Studio

Five modes plus one embedded sub skill. Pick the mode(s), read only the matching reference file.

| The user wants to... | Mode | Read |
|---|---|---|
| Understand how a game works and list its important features | **A. Teardown** | `references/teardown.md` |
| Turn those features into something for their own game | **B. Integrate** | `references/integration.md` |
| Fix generic, cluttered, or "AI-looking" UI/UX | **C. Deslop** | `references/ui-deslop.md` |
| Model a game asset in Blender like a working professional | **D. Pro 3D** | `references/pro-3d-workflow.md` + `references/sketchfab-anatomy-clothing-animals-weapons.md` |
| Turn a description into a plan and build the model with scripts | **E. Auto-model** | `references/auto-modeling.md`, `references/plan-schema.md`; humans/clothing/creatures: `references/organic-creature-human.md`; weapons/tools: `references/weapons-tools.md`; quantitative Sketchfab rules: `references/sketchfab-anatomy-clothing-animals-weapons.md` |
| Anything about design, engines, Blender, rendering, shipping | **Sub skill** | `references/game-studio-100/INDEX.md` |

Typical chain: A -> B -> (C for UI, D or E for assets) -> sub skill for implementation. Say which mode you are in.

## Scope and limits (read first)

- "Reverse engineering" here means **design analysis**: playing, watching legitimate footage, reading official docs, patch notes, wikis, postmortems, and talks. It does **not** mean decompiling, extracting, or reusing a game's code, models, textures, music, or maps, and it never means bypassing DRM or anti-cheat.
- Ideas and mechanics are generally reusable; specific expression is not (art, characters, names, code, level layouts, trade dress). Patents can cover some mechanics. This is general guidance, not legal advice; point the user to a lawyer for anything commercial and unclear.
- If the user truly wants binary-level reverse engineering for security research or interoperability on software they are authorized to study, say that is a different task and handle it separately.
- Never claim to have played a game or verified a feature you only read about. Mark every finding **Observed** (seen in footage/play), **Documented** (official or reputable source, cite it), or **Inferred** (your guess). If evidence is thin, say so.

## Core workflow

1. **Frame**: what game(s), what the user's own game is (genre, engine, scope, art style), and the goal. If the user's game is unknown, assume a small prototype and state that.
2. **Gather evidence** with web search / fetch / image search if available. Save source URLs. If no tools are available, ask the user for notes, footage descriptions, or uploads.
3. **Run the mode**, producing a file when the output is long (matrix, plan, audit) and a short summary in chat.
4. **Recommend one path.** Compare only what matters (impact, fit, cost, risk) and finish with a single clear recommendation and the next concrete step.
5. **Check output** against the mode's checklist before delivering.

## Bundled files & Studio 9.75/10 Pipeline

- **Asset Tiers (8 GB Normal Baseline & High-Res Effects)**:
  - `40` canonical GLB exports (`35` `plan_tools.PRESETS` + `6` human presets across base, hero armor, and full layered apparel, minus standalone `human()` base override) cleanly validated against `9.75/10.00` global-consensus gates (`>= 9.50` per pillar, zero non-manifold/welded boundary edges).
  - `2048x2048` Cycles-baked PBR atlases (`_basecolor`, `_normal`, `_orm`, plus `_emissive` where glowing) for all `6` humans, `6` creatures (`ogre`, `goblin`, `quadruped`, `dragon`, `serpent`, `spider`), and architecture (`house_basic`); `1024x1024` Cycles PBR atlases for weapons, shields, tools, props, and nature, keeping **8 GB RAM** runtime smooth at 60 FPS (`Balanced`) while empowering **High-Res Effects** & **Ultra** tiers (`12–16 GB+`).
  - `20` fully rigged & articulated assets with normalized vertex weights, shape-key morphs, and playable NLA clips (`6` humans with `74–108` bones + facial morphs, `6` creatures with jaw/wing/thorax morphs & idle/locomotion/attack clips, and `8` mechanical weapons/tools/architecture: `bow`, `crossbow`, `staff`, `flintlock_pistol`, `blaster`, `lantern`, `fishing_rod`, `house_basic`).
- `references/sketchfab-anatomy-clothing-animals-weapons.md` - quantitative Sketchfab study tables for humanoid X/Y/Z (female bust vs. male pectoral slab), clothing layering/thickness/bridging, animal/creature anatomy, and weaponry construction.
- `assets/teardown_template.md` - fill-in teardown + feature matrix.
- `scripts/plan_tools.py`, `scripts/plan_core.py`, `scripts/presets_extra.py` - pure-Python parametric plan generators, `validate()`, triangle estimator, and rarity/colorway variant palettes (runs without Blender).
- `scripts/anime_body_builder.py`, `scripts/anime_character_style.py`, `scripts/anime_pbr_baker.py` - organic humanoid builder, physically offset multi-layer apparel/hair/face geometry, and Cycles AO + De-AI skin/cloth/iris baker.
- `scripts/creature_builder.py` - manifold procedural anatomy & articulation specs for `ogre`, `goblin`, `quadruped`, `dragon`, `serpent`, and `spider`.
- `scripts/weapon_prop_builder.py` - manifold bevel/loft/lathe procedural geometry & mechanical rig specs (`bow`/`crossbow` tip-locked strings, `wrench` 15° horseshoe head + 12-point box end, `house_basic` hinged door/shutters, etc.).
- `scripts/universal_pbr_baker.py` - deterministic Cycles AO + multi-channel ORM/normal/albedo/emissive baker for creatures, weapons, tools, props, nature, and architecture.
- `scripts/articulation_builder.py` - unified `human_studio`, `creature_studio`, and `mechanical` armature builder, capsule/flex/rigid weight assigner, shape-key morph injector, and NLA strip exporter.
- `scripts/blender_plan_build.py` - headless Blender 4.0+ builder: generates geometry, bakes Cycles PBR textures, rigs & animates, exports `.glb`/`.fbx`, and renders multi-angle Cycles previews.
- `scripts/quality_audit_suite.py` - 2-worker parallel batch builder (`--build-all`), in-Blender post-GLB 10-pillar verifier (`--verify-glbs`), and 5 dark-studio showcase sheet generator (`--make-sheets`).
- `scripts/blender_reference_setup.py`, `scripts/blender_mesh_audit.py`, `scripts/blender_organic_finish.py`, `scripts/blender_pro_finish.py` - standalone scene setup, audit, sculpting prep, and hard-surface finish utilities.

### Headless Blender 4.0+ Execution

Verified headless on Blender 4.0.2 (pass `--python-exit-code 1` and strip pyenv version shims from `PATH` when launching Blender from virtualenvs so system/Blender `numpy` resolves cleanly):
```bash
python3 skills/game-teardown-studio/scripts/quality_audit_suite.py --build-all --out-dir /tmp/studio_build --export-models-dir lotm_vertical_slice/assets/models --workers 2
python3 skills/game-teardown-studio/scripts/quality_audit_suite.py --verify-glbs lotm_vertical_slice/assets/models --report /tmp/studio_audit.json
```
