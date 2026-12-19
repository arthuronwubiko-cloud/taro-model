# Mode E: Auto-model (words -> plan -> Blender build -> check)

Goal: take the user's description, make a written plan, and build the model with Blender scripts.

## 0. Know what you can run (check in this order, say which you found)
1. **A Blender MCP server in the tool list** (use `tool_search`/the tool list; search the connector directory with `search_mcp_registry` for "blender"). If one is connected, send the build script through its code-execution tool. Tool names vary by server, so read them instead of guessing. Do not assume one exists: at last check the connector directory had no Blender server.
2. **Blender on the machine Claude runs commands on** (`which blender`). Run the scripts directly.
3. **Neither** (typical in chat): deliver `plan.json` + the exact command for the user to run, then iterate from the report/screenshots they send back. Say plainly that nothing was built or viewed yet.
`plan_tools.py` (validate, estimate, summarize, presets) runs anywhere with Python and needs no Blender.

## 1. Read the user's words into a brief
Extract: object, style (low-poly / stylized / realistic), setting or era, scale or size words, platform and budget, colors/materials, must-have details, and anything ambiguous. Ask at most one question, only if it changes the result; otherwise assume and list assumptions.

Heuristics (labelled as guesses; adjust to the user's intent):
| User words | Plan effect |
|---|---|
| low-poly, retro, mobile | `shading: flat`, segments 6-10, small `budget_tris` |
| stylized, cartoon | smooth, bevels 2 segments, bold color materials, simplified shapes |
| realistic, detailed, hero | segments 16-32, more parts and bevels, bigger budget, plan normal-map bake |
| big/huge/tiny | scale from a *real* reference dimension, not a guess |
| medieval, rusty, sci-fi etc. | material palette and wear notes; keep as materials, not geometry |

## 2. Research references (web / image search / connected knowledge sources)
For each key part find: real dimensions and ratios, construction, 2-3 visual references. Record URL + what you used it for in `references`. Use references to study proportions and construction; do not trace or copy copyrighted art or game models. If a dimension is not found, mark it as an estimate in the plan's Assumptions.

## 3. Write the plan (this is the deliverable the user approves)
1. Start from a preset if one fits: `python scripts/plan_tools.py make sword blade_len=1.1 -o plan.json`; otherwise write the JSON by hand following `references/plan-schema.md`.
2. `python scripts/plan_tools.py validate plan.json` then `estimate plan.json`, and fix errors.
3. `python scripts/plan_tools.py summarize plan.json` to get the markdown plan; add references, dimension sources, assumptions, risks.
4. Show the plan to the user and get a go-ahead for anything large or ambiguous. For a small, clear request, state the plan briefly and proceed.

## 4. Build
`blender -b -P scripts/blender_plan_build.py -- plan.json out_dir` (or send the script through the MCP server). It builds parts, materials, modifiers, saves `.blend`, exports `.glb`/`.fbx`, renders Workbench previews, and writes `<name>_report.json` with the real triangle count.

## 5. Verify and iterate (max 3 rounds)
- Read the report: triangles vs budget.
- View the preview PNGs next to the references: proportions, silhouette, missing parts.
- Change plan parameters (not the scripts), rebuild, compare again.
- Run `scripts/blender_mesh_audit.py` and `scripts/blender_pro_finish.py` as needed, then check scale/orientation in the engine.
Stop when the model reads correctly at game camera distance; do not chase tiny detail.

## 6. Report honestly
List: what was built and verified (with evidence: report numbers, preview files), what was only planned, assumptions, and what needs manual work (sculpting, hand-painted textures, rigging). Recommend one next step.

## Organic, humans, creatures, weapons, tools
Read `references/organic-creature-human.md` for humans/creatures and `references/weapons-tools.md` for weapons/tools. Pick the closest preset, adjust parameters from your research, rebuild, compare previews to references.

## Limits
- Primitive, skin-modifier, and loft modeling gives props, blockouts, stylized weapons/tools, and **base meshes** for humans and creatures (with a generated rig). Finished organic art (sculpt detail, faces, hands, retopo, hand-painted textures) is still manual work; say so.
- All Blender scripts are untested in Blender here; only the pure-Python tools and the geometry bookkeeping were tested (with stand-ins). Blender API details change between versions. Run on a copy and send errors back for a fix.
