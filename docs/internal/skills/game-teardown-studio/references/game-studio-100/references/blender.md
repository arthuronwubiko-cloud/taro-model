# Blender (skills 23-32)

Version note: written for Blender 3.x/4.x concepts. Menu names and Python API details shift between versions; confirm against current docs.

23. **Workflow and units** - Set Metric units and scale 1.0 to match the engine, name objects, organize collections, save incrementally. Check: a 1 m cube is 1 m in the engine.
24. **Blockout and hard-surface** - Block big shapes first, then bevel and detail; use modifiers (Mirror, Bevel, Array) non-destructively. Check: silhouette reads at thumbnail size.
25. **Topology and low-poly** - Quads, even density, edge loops at deformation joints, strip hidden faces. Check: stays inside the triangle budget.
26. **Sculpting and retopology** - Sculpt high-poly for detail, retopologize to a game mesh, bake normals. Check: low-poly plus normal map matches the sculpt.
27. **UV unwrapping** - Mark seams on hidden edges, keep consistent texel density, pack with margin. Check: checker texture shows no stretching.
28. **PBR texturing** - Base color, roughness, metallic, normal, AO; keep albedo free of baked lighting. Check: looks right under several HDRIs.
29. **Rigging** - Clean bone hierarchy, correct weights, IK for limbs, deform vs control bones separated. Check: extreme poses do not collapse.
30. **Animation** - Key poses, then breakdowns, then polish curves; use NLA for reusable clips; loops must match first/last frame. Check: idle, walk, run loop without pops.
31. **Geometry nodes and procedural** - Scatter, arrays, modular kits, parametric props. Check: a parameter change updates all instances.
32. **Scripting and export** - Apply transforms, check normals, export glTF (.glb) or FBX with matching axes and scale. See `scripts/blender_batch_export.py`. Check: imports in the engine with correct orientation, scale, and materials.

## Extended (73-82)

73. **Modifier stacks and kitbashing** - Order matters (Mirror, Bevel, Weighted Normal near the end); reuse parts across props. Check: edits upstream still behave.
74. **Modular environment kits** - Grid-aligned pieces with consistent pivots and snapping. Check: pieces tile without gaps.
75. **Character modeling** - Edge loops around eyes, mouth, joints; A- or T-pose; clothing as separate layers. Check: deforms cleanly at the shoulder and hip.
76. **Hair, fur, and cloth** - Hair cards or curves for games, cloth simulation baked to animation or approximated with bones. Check: result is engine-compatible, not Blender-only.
77. **Texture painting and trim sheets** - Trim sheets and tiling textures for efficiency; vertex colors for variation. Check: environment textures reuse, not unique per prop.
78. **Shape keys and facial animation** - Visemes, blinks, expressions; naming that matches engine blendshape imports. Check: shape keys survive export.
79. **Simulation** - Rigid body, smoke, fluid; bake to flipbook textures or cached meshes for game use. Check: baked output plays without the simulation.
80. **Mocap cleanup and retargeting** - Remove foot slide and jitter, retarget to your rig, trim loops. Check: loop point is seamless.
81. **Asset libraries and add-ons** - Asset browser, linked libraries, small Python add-ons for repeated tasks. Check: a teammate can find and reuse any asset.
82. **Stylized and 2D-in-3D** - Grease Pencil, toon shaders, Freestyle outlines. Check: style holds from every camera angle.
