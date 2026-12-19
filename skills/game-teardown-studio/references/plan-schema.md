# plan.json schema (read by scripts/plan_tools.py and scripts/blender_plan_build.py)

```json
{
  "name": "iron_sword",
  "style": "stylized low-poly",
  "units": "m",
  "budget_tris": 1500,
  "shading": "smooth",
  "clean_scene": true,
  "references": [{"url": "https://...", "note": "blade length ratio"}],
  "materials": {"steel": {"color": [0.65, 0.67, 0.72], "metallic": 1.0, "roughness": 0.35}},
  "parts": [
    {"name": "blade", "shape": "prism", "material": "steel", "location": [0, 0, 0.22],
     "rotation_deg": [0, 0, 0], "points": [[-0.035, 0], [0.035, 0], [0.035, 0.8], [0, 0.9], [-0.035, 0.8]],
     "depth": 0.012, "plane": "xz", "bevel": 0.001, "bevel_segments": 2}
  ],
  "export": {"format": "glb"},
  "preview": {"views": ["front", "side", "three_quarter"], "res": 512}
}
```

## Shapes and their parameters
| shape | required | optional |
|---|---|---|
| `box` | `size` [x,y,z] | |
| `cylinder` | `radius`, `depth` | `segments` (default 16) |
| `cone` | `radius1` (base), `depth` | `radius2` (tip, default 0), `segments` |
| `sphere` | `radius` | `segments`, `rings`, `scale` [x,y,z] for ellipsoids |
| `prism` | `points` [[a,b],...] (>= 3), `depth` | `plane`: `xz` (default, extrudes along Y), `xy`, `yz` |
| `lathe` | `profile` [[radius, z],...] (>= 2) | `segments` |
| `skin` | `nodes` [{id, pos, radius}], `edges` [[idA, idB],...] | `root`, `subdiv` (default 2), `smooth` |
| `loft` | `sections` [{pos:[x,y,z], radius: r or [rx,ry]}, ...] (>= 2) | `segments`, `caps` |

Cylinders and cones are centered on their `location` and run along Z. Boxes and spheres are centered too, so a box that stands on the ground has `location.z = size.z / 2`.

## Common part keys
`name` (unique), `material`, `location` [x,y,z] metres, `rotation_deg` [x,y,z], `scale` [x,y,z],
`bevel` (width in m), `bevel_segments`, `mirror` (e.g. `["x"]`), `array` (`{"count": 4, "offset": [0.1, 0, 0]}`), `jitter` (`{"amount": 0.01, "seed": 1}`, organic irregularity).

## Rig (optional, top level)
`"rig": {"type": "from_skin", "source": "<skin part name>", "rigid": {"<part>": "<bone>"}}` builds an armature from the skin graph (one bone per edge, named after the tail node), auto-weights the source part, and parents rigid parts to bones. Auto-weights can fail on odd meshes; the build then warns and you weight manually (Ctrl+P > With Automatic Weights).

## Conventions
- Metres, Z up, front of the model faces -Y.
- `shading`: `flat` for low-poly looks, `smooth` adds weighted normals.
- 35 presets (`plan_tools.py list-presets`): props (crate, barrel, chair, table, lamp_post, tree_lowpoly, rock, house_basic), weapons, tools, humans, creatures.
- Primitives, skin-modifier bodies, and lofts make props, blockouts, and **stylized base meshes**. Finished sculpts, face detail, and hand-painted textures are manual steps.
