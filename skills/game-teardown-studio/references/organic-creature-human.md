# Organic shapes, humans, and creatures

What the scripts do: build a **stylized base mesh** from a stick-figure graph (Skin modifier + Subdivision) and lofted tubes (tails, horns, limbs), plus a generated rig. That gives correct proportions, clean pose (A-pose), and a rig fast. It does **not** produce finished, sculpted, textured characters. Be explicit about that with the user.

## Plan shapes for organic work
- `skin`: nodes with `pos` and `radius` [rx, ry] plus `edges` between node ids; Skin + Subsurf turn it into a smooth body. Name paired nodes `.L` (+X) and `.R` (-X).
- `loft`: tube through `sections` (tails, horns, tentacles, bow limbs, curved handles).
- `sphere` with `scale` for heads, eyes, bellies; `prism` for wing membranes and ears.
- `jitter` ({"amount": m, "seed": n}) breaks perfect symmetry on spheres/lofts for rocks, hides, and bark.
- `rig` ({"type": "from_skin", "source": "body", "rigid": {"head": "head_base"}}) builds one bone per skin edge, auto-weights the body, and parents rigid parts to bones.

## Humans (`anime_male`, `anime_female`, `ogre`, `goblin`)
- Consult `references/sketchfab-anatomy-clothing-animals-weapons.md` for full 3-axis (`X, Y, Z`) tables distilled from 91 public Sketchfab models.
- **Vertical `Z` Landmarks (height `H = 1.0`):** `7.25–7.6` heads realistic / `7.5–8.2` stylized anime; **knee `0.270–0.278H`**, pelvic floor `0.465–0.485H`, hip flare `0.495–0.520H`, natural waist `0.608–0.628H`, bust/pec apex `0.722–0.750H`, clavicle `0.815–0.840H`.
- **Female Bust vs. Male Pectorals:**
  - *Female bust:* `W:Z ≈ 1.03–1.10:1` teardrop (`wz_top:wz_bot ≈ 1.65:1`), splayed outward `14°–20°`, apex separation `64–70%` of ribcage width, forward projection `+0.048–0.088H`.
  - *Male pectoral slab:* **Never** reuse rounded breast domes (`(1-r^2)^p`). Model as a **planar superellipse plateau** (`p ≈ 3.4–4.0`, `W:Z ≈ 1.65–1.92:1`), flush clavicular origin (`0.815H`), crisp horizontal inferior costal shelf (`0.715–0.730H`, `0°` droop), narrow `0.004–0.008H` sternal furrow, `38°–47°` diagonal axillary turn, and shallow `+0.008–0.022H` slab relief.
- **Do not** trace or copy a real identifiable person's likeness or copyrighted character mesh/costume.

## Clothing & Layered Garments
- Follow a **4-tier offset stack** (`0–2 mm` tights → `3–6 mm` underlayer → `8–18 mm` outer coat/skirt → `12–28 mm` belts/armor with `3–6 mm` belt cinch indentation).
- **Male Chest Tension-Bridging:** Outer shirts and jackets must tension-bridge across the sternal furrow and under-pec line (dampen pec relief, never scale pec height by cloth offset) so garments don't form round breast bumps.
- **Modeled Thickness & Joins:** Add `3–8 mm` return lips (`10–20 mm` fur/padded collars, `5–12 mm` armor bevels) on collars, cuffs, hems, and boot tops; use set-in armscye seams, unified Y-forked trouser crotch saddles, and independent conical/pleated gravity-draped skirts (`>= 12–18 mm` thigh clearance).

## Creatures (`quadruped`, `dragon`, `serpent`, `spider`)
- Replace cylindrical stick legs and circular tube torsos with true biomechanical silhouettes from `references/sketchfab-anatomy-clothing-animals-weapons.md`:
  - **Deep-Narrow Ribcage Barrel:** `ribcage_Z : ribcage_X ≈ 1.30–1.70:1` (opposite of human wide-flat chest) tapering into a clear **abdominal tuck-up** (`0.50–0.58Hw`) and muscular haunch triangle.
  - **Locomotion Joint Heights (withers `Hw = 1.0`):** Digitigrade (canine/feline/dragon) elbows `0.48–0.52`, carpus `0.16–0.20`, hock `0.26–0.32` with classic Z-bent hindlimb; Unguligrade (horse/stag) high carpus `0.28–0.32` and high hock `0.34–0.40`; Plantigrade (bear) low carpus `0.10–0.14` and hock `0.14–0.18` with shoulder hump; Avian/Dragon **3-bone Z-folded wing** (`humerus → forearm → manus`) with tiered primary/secondary feather cards.
  - **Skull & Surfaces:** 2-block cranium + tapered snout wedge + brow stop; block fur/manes/feathers as overlapping directional shingled clumps rather than uniform noisy spheres.

## Professional organic pipeline (what to tell the user comes next)
1. **Reference sheet**: front/side/back, muscle and bone landmarks, material notes.
2. **Base mesh** from the plan (this skill).
3. **Sculpt**: `scripts/blender_organic_finish.py` (bake modifiers, optional voxel remesh, add Multires), then block big forms, secondary forms, then fine detail. Done by hand in Sculpt Mode.
4. **Retopology** to a clean game mesh (edge loops around eyes, mouth, joints), **UVs**, **bake** normals/AO, **texture**.
5. **Rig and weight paint check**: bend every joint to extremes; fix with weights.
6. **Pose test and export**; confirm in the engine.
Steps 3-5 are manual work (or other tools); say so rather than implying the script finished them.

## Checks
- Silhouette reads cleanly from front, side, and 3/4; knee sits at `~0.275H`, male chest reads planar (not rounded), and animal ribcages show deep-narrow `Z:X` compression + abdominal tuck-up.
- Garments exhibit modeled collar/cuff/hem thickness and proper chest tension-bridging without skin clipping.
- Joints bend without collapsing; triangle count within budget (hero characters `20–80k` AAA, `5–15k` mobile/indie).
