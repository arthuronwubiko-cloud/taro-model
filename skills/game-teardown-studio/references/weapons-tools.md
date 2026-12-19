# Weapons and tools for games

All presets are **non-functional visual props** made from primitives; they contain no working-mechanism detail.

Presets: weapons: `axe, war_hammer, mace, spear, dagger, sword, shield, bow, crossbow, staff, flintlock_pistol, blaster`. Tools: `hammer, pickaxe, shovel, wrench, saw, torch, lantern, fishing_rod`.
Examples: `python scripts/plan_tools.py make sword blade_len=1.2 -o plan.json`, `make axe handle=1.1 blade=0.25`, `make bow height=1.7 draw=0.2`.

## Design rules that make game weapons/tools read well (distilled from Sketchfab)
- Consult `references/sketchfab-anatomy-clothing-animals-weapons.md` for per-class proportion tables across daggers, katanas, greatswords, axes, polearms, warhammers, bows/crossbows, staves, and firearms.
- **Silhouette & Blade/Head Ratios:** Unique outline at thumbnail size; daggers `0.62–0.68` blade/total, swords/katanas `0.72–0.78`, axes head span `0.35–0.45` haft, staves finial `0.18–0.25` height.
- **Readable Edge Bevel Thickness (No Paper Blades):** Keep `1.5–2.5 mm` chamfered edge flats on realistic blades and `3–6 mm` on stylized swords/axes (`4–8 mm` cheek bevels on hammers) so specular highlights catch at game-camera distance. Use true diamond, flattened hexagonal, `shinogi-zukuri`, or fullered cross-sections rather than flat slabs.
- **Elliptical / Octagonal Grips (Zero Broomstick Cylinders):** Model handles with laterally compressed elliptical/octagonal cross-sections (`major:minor ≈ 1.35:1–1.60:1`), palmswells, stop-rings, and counterweight pommels (`0.10–0.13` sword length); firearm pistol grips sit at `104°–115°` rake with a 3-mass breakup (barrel/shroud + receiver/mag + stock/grip).
- **Engineered Collars & Sockets (No Bare Primitive Interpenetration):** Seat axe/hammer/spear heads via wrap-around riveted eye sockets, bolster collars, or ringed ferrules; seat sword blades with `habaki`/ricasso collars (`guard:blade ≈ 2.2–4.8×`); seat magic orbs inside pronged cradle claws.
- **Hierarchy & 60 / 30 / 10 Material Zoning:** Big primary forms (`60%` steel/receiver/dark wood), secondary contrast (`30%` leather/grip/blade bevel/furniture), and focal accents (`10%` brass/gold trim/runes/optics). Wear edges and contact zones selectively.
- **Game-ready:** Origin `(0, 0, 0)` at the primary grip hold point, forward = `-Y`, consistent metric scale, separate parts only if they animate (bow string, crossbow prod/trigger).

## Research
Use web/image search for real dimensions, historical or real-world construction, and style references. Record URLs. Study shapes; do not copy specific designs from copyrighted games or characters.

## Checks
- Reads correctly at game camera distance (`1.5–6 mm` beveled edges catch light); origin sits cleanly at the elliptical/octagonal hand hold point.
- Head-to-haft and blade-to-guard junctions include collars/sockets (no naked primitive clipping); `60/30/10` material split applied.
- Budget respected (props often `500–5000` tris); exports with correct scale (metres) and orientation.
