# Mode D: Blender and 3D modeling like a working professional

What separates pro work from generic output: **reference-driven proportions, a planned workflow, intentional imperfection, and technical hygiene.**

## 0. What Claude can and cannot do
- Can: plan the asset, gather references, write Blender Python (`bpy`) to build blockouts, set up scenes, apply modifiers, audit meshes, and export; guide manual steps in detail.
- Cannot: judge shape by eye the way a modeler does, or run Blender if it is not installed. Be honest about this. For organic or highly detailed assets, recommend manual sculpting and use scripts for setup, cleanup, and repeatable parts.

> Want Claude to generate the model from a description? Use Mode E: `references/auto-modeling.md`.

## 1. Brief
Write down: what it is, game genre/camera distance, art style, platform, triangle budget, texture size/texel density, engine, deliverables. Ask for missing items only if they change the result; otherwise assume and state.

## 2. Gather references (like a pro uses PureRef)
- Search the web for: real-world photos, orthographic/blueprint views, material close-ups, wear/damage examples, and 2-3 *style* references from games or concept art.
- Use image search and web search when available; record URL, what it is, and license if shown.
- Use references to **study proportions, construction, and materials**. Do not trace or reproduce copyrighted artwork or game models. Prefer real-world and public-domain/CC sources for shape.
- Extract numbers: real dimensions, ratios (e.g. blade length to handle), thickness, bevel sizes.
- Produce a short reference sheet: shape notes, material notes, silhouette notes.

## 3. Pipeline (follow in order)
1. **Scene setup**: metric units, scale 1.0, collections (REFERENCE, HIGH, LOW, EXPORT), name everything. Run `scripts/blender_reference_setup.py` for image planes.
2. **Blockout**: primitives matching reference proportions, silhouette first, check from thumbnail distance.
3. **Primary forms**: refine big shapes with non-destructive modifiers (Mirror, Bevel, Array, Boolean with cleanup).
4. **Secondary/tertiary detail**: panel lines, fasteners, wear. Put detail in normal maps for game assets, not geometry.
5. **Topology and budget**: quads where it deforms, triangles fine for static game meshes; run `scripts/blender_mesh_audit.py` against the budget.
6. **UVs**: seams on hidden edges, consistent texel density, checker test.
7. **Bake and texture**: high-to-low normal/AO bakes, PBR maps, albedo free of baked light.
8. **Finish**: run `scripts/blender_pro_finish.py` (bevels catch light; weighted normals fix shading).
9. **Verify against reference**: overlay or side-by-side; fix proportion errors before polish.
10. **Export** (glTF/FBX), import into the engine, check scale, orientation, materials. See `references/game-studio-100/references/blender.md` skills 23-32, 73-82.

## 4. Human-pro habits
- Silhouette and proportion before detail; squint test.
- Bevel almost every hard edge (real objects have tiny rounded edges).
- Break symmetry slightly: wear, dents, scratches concentrated where hands and impacts happen; avoid uniform noise.
- Vary roughness; edges are shinier and dirt collects in crevices.
- Consistent detail density across the object; no tiny details on a huge flat surface.
- Reuse trim sheets and modular parts.
- Save iteratively (v001, v002), keep a clean outliner, apply scale, delete loose geometry.
- Time-box each stage; stop polishing when the in-engine view at game camera distance looks right.

## Checklist
- References gathered and cited; proportions measured.
- Budget, UV, scale, and naming checks pass (audit script).
- Looks right at game camera distance in the engine, not just in the viewport.
