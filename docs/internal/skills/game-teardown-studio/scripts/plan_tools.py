"""Pure-Python (no Blender) tools for model plans: presets, validation, tri estimates, plan summary.
CLI:
  python plan_tools.py list-presets
  python plan_tools.py make <preset> [key=value ...] -o plan.json
  python plan_tools.py validate plan.json
  python plan_tools.py estimate plan.json
  python plan_tools.py summarize plan.json        # markdown plan skeleton
"""
import json, math, sys, argparse

SHAPES = {
    "box":      {"req": ["size"]},
    "cylinder": {"req": ["radius", "depth"]},
    "cone":     {"req": ["radius1", "depth"]},
    "sphere":   {"req": ["radius"]},
    "prism":    {"req": ["points", "depth"]},
    "lathe":    {"req": ["profile"]},
    "skin":       {"req": ["nodes", "edges"]},   # skin-modifier organic body from a stick-figure graph
    "loft":            {"req": ["sections"]},         # tube through sections (tails, horns, limbs, curved handles)
    "anime_body":      {"req": ["nodes", "edges", "body_type", "proportions"]},  # continuous parametric anime quad-mesh body
    "procedural_mesh": {"req": ["builder"]},          # custom deterministic all-quad/hard-surface bmesh generator
}

# ---------- presets (return plan dicts) ----------
from plan_core import MATS, _part, _plan, apply_apex_rarity_to_plan
import weapon_prop_builder

def crate(size=0.6, post=0.05, rarity="common"):
    bp = {"size": size, "post": post}
    parts = [
        _part("crate_planks", "procedural_mesh", "wood", (0, 0, 0), builder="crate_planks", builder_params=bp),
        _part("crate_frame", "procedural_mesh", "dark_wood", (0, 0, 0), builder="crate_frame", builder_params=bp),
    ]
    return apply_apex_rarity_to_plan(_plan("crate", "stylized braced wooden prop crate", 8000, ["wood", "dark_wood"], parts), rarity)


def barrel(height=0.9, radius=0.35, rarity="common"):
    bp = {"height": height, "radius": radius}
    parts = [
        _part("barrel_staves", "procedural_mesh", "wood", (0, 0, 0), builder="barrel_staves", builder_params=bp),
        _part("barrel_hoops", "procedural_mesh", "iron", (0, 0, 0), builder="barrel_hoops", builder_params=bp),
    ]
    return apply_apex_rarity_to_plan(_plan("barrel", "stylized coopered oak barrel with iron hoops", 8000, ["wood", "iron"], parts), rarity)


def sword(blade_len=0.9, blade_w=0.07, handle_len=0.22, guard_w=0.25, rarity="common"):
    bp = {"blade_len": blade_len, "blade_w": blade_w, "handle_len": handle_len, "guard_w": guard_w}
    parts = [
        _part("sword_blade", "procedural_mesh", "steel", (0, 0, 0), builder="sword_blade", builder_params=bp),
        _part("sword_fuller", "procedural_mesh", "iron", (0, 0, 0), builder="sword_fuller", builder_params=bp),
        _part("sword_guard", "procedural_mesh", "gold", (0, 0, 0), builder="sword_guard", builder_params=bp),
        _part("sword_grip", "procedural_mesh", "leather", (0, 0, 0), builder="sword_grip", builder_params=bp),
    ]
    return apply_apex_rarity_to_plan(_plan("sword", "stylized fuller-ground arming sword", 8000, ["steel", "iron", "gold", "leather"], parts), rarity)


def shield(radius=0.4, rarity="common"):
    bp = {"radius": radius}
    parts = [
        _part("shield_body", "procedural_mesh", "wood", (0, 0, 0), builder="shield_body", builder_params=bp),
        _part("shield_rim", "procedural_mesh", "iron", (0, 0, 0), builder="shield_rim", builder_params=bp),
        _part("shield_boss", "procedural_mesh", "steel", (0, 0, 0), builder="shield_boss", builder_params=bp),
    ]
    return apply_apex_rarity_to_plan(_plan("shield", "stylized domed buckler shield with riveted rim", 8000, ["wood", "iron", "steel"], parts), rarity)


def chair(seat_h=0.45, seat=0.42, back_h=0.45):
    bp = {"seat_h": seat_h, "seat": seat, "back_h": back_h}
    parts = [
        _part("chair_seat", "procedural_mesh", "wood", (0, 0, 0), builder="chair_seat", builder_params=bp),
        _part("chair_frame", "procedural_mesh", "dark_wood", (0, 0, 0), builder="chair_frame", builder_params=bp),
    ]
    return _plan("chair", "stylized spindle-back timber chair", 6000, ["wood", "dark_wood"], parts)


def table(length=1.2, width=0.7, height=0.75):
    bp = {"length": length, "width": width, "height": height}
    parts = [
        _part("table_top", "procedural_mesh", "wood", (0, 0, 0), builder="table_top", builder_params=bp),
        _part("table_frame", "procedural_mesh", "dark_wood", (0, 0, 0), builder="table_frame", builder_params=bp),
    ]
    return _plan("table", "stylized braced tavern table", 6000, ["wood", "dark_wood"], parts)


def lamp_post(height=3.0):
    bp = {"height": height}
    parts = [
        _part("lamp_post_pole", "procedural_mesh", "iron", (0, 0, 0), builder="lamp_post_pole", builder_params=bp),
        _part("lamp_post_glass", "procedural_mesh", "glass_warm", (0, 0, 0), builder="lamp_post_glass", builder_params=bp),
    ]
    return _plan("lamp_post", "stylized Victorian iron street lamp post", 8000, ["iron", "glass_warm"], parts)


def tree_lowpoly(trunk_h=1.5, crown_r=1.0):
    bp = {"trunk_h": trunk_h, "crown_r": crown_r}
    parts = [
        _part("tree_trunk", "procedural_mesh", "wood", (0, 0, 0), builder="tree_trunk", builder_params=bp),
        _part("tree_crown", "procedural_mesh", "leaf", (0, 0, 0), builder="tree_crown", builder_params=bp),
    ]
    return _plan("tree_lowpoly", "stylized multi-lobed tree with root buttresses", 8000, ["wood", "leaf"], parts, shading="flat")


def rock(size=0.8):
    bp = {"size": size}
    parts = [
        _part("rock_boulder", "procedural_mesh", "stone", (0, 0, 0), builder="rock_boulder", builder_params=bp),
        _part("rock_moss", "procedural_mesh", "leaf", (0, 0, 0), builder="rock_moss", builder_params=bp),
    ]
    return _plan("rock", "stylized angular cliff boulder cluster with moss caps", 6000, ["stone", "leaf"], parts, shading="flat")


def house_basic(width=4.0, depth=3.0, wall_h=2.5, roof_h=1.4):
    bp = {"width": width, "depth": depth, "wall_h": wall_h, "roof_h": roof_h}
    parts = [
        _part("house_stone", "procedural_mesh", "stone", (0, 0, 0), builder="house_stone", builder_params=bp),
        _part("house_walls", "procedural_mesh", "plaster", (0, 0, 0), builder="house_walls", builder_params=bp),
        _part("house_timber", "procedural_mesh", "dark_wood", (0, 0, 0), builder="house_timber", builder_params=bp),
        _part("house_roof", "procedural_mesh", "roof", (0, 0, 0), builder="house_roof", builder_params=bp),
        _part("house_door", "procedural_mesh", "dark_wood", (0, 0, 0), builder="house_door", builder_params=bp),
        _part("house_windows", "procedural_mesh", "glass_warm", (0, 0, 0), builder="house_windows", builder_params=bp),
        _part("house_shutters_L", "procedural_mesh", "dark_wood", (0, 0, 0), builder="house_shutters_L", builder_params=bp),
        _part("house_shutters_R", "procedural_mesh", "dark_wood", (0, 0, 0), builder="house_shutters_R", builder_params=bp),
    ]
    articulation = weapon_prop_builder.get_mechanical_articulation("house_basic", bp)
    p = _plan(
        "house_basic",
        "stylized Tudor timber-framed cottage with hinged door, shutters, plinth & chimney",
        24000,
        ["plaster", "roof", "dark_wood", "stone", "glass_warm"],
        parts,
        tex_size=2048,
        rig={"type": "mechanical", "weight_all": True},
        articulation=articulation,
    )
    p["preview"] = {"views": ["front", "three_quarter", "side", "posed"], "res": 768, "engine": "CYCLES", "samples": 24}
    return p

PRESETS = {f.__name__: f for f in (crate, barrel, sword, shield, chair, table, lamp_post, tree_lowpoly, rock, house_basic)}
import presets_extra
PRESETS.update(presets_extra.PRESETS)

# ---------- validation ----------
def validate(plan):
    errs, warns = [], []
    for k in ("name", "parts"):
        if k not in plan:
            errs.append(f"missing top-level key '{k}'")
    mats = plan.get("materials", {})
    seen = set()
    for i, p in enumerate(plan.get("parts", [])):
        tag = f"part[{i}] '{p.get('name', '?')}'"
        if "name" not in p:
            errs.append(f"{tag}: missing name")
        elif p["name"] in seen:
            errs.append(f"{tag}: duplicate name")
        seen.add(p.get("name"))
        sh = p.get("shape")
        if sh not in SHAPES:
            errs.append(f"{tag}: unknown shape '{sh}' (use {sorted(SHAPES)})")
            continue
        for r in SHAPES[sh]["req"]:
            if r not in p:
                errs.append(f"{tag}: shape '{sh}' needs '{r}'")
        if sh == "prism" and len(p.get("points", [])) < 3:
            errs.append(f"{tag}: prism needs >= 3 points")
        if sh == "skin":
            ids = [n.get("id") for n in p.get("nodes", [])]
            if len(set(ids)) != len(ids) or len(ids) < 2:
                errs.append(f"{tag}: skin nodes need unique ids and at least 2 nodes")
            for e in p.get("edges", []):
                if len(e) != 2 or e[0] not in ids or e[1] not in ids:
                    errs.append(f"{tag}: bad edge {e}")
            if p.get("root", ids[0] if ids else None) not in ids:
                errs.append(f"{tag}: root not in nodes")
            for n in p.get("nodes", []):
                if not (isinstance(n.get("pos"), list) and len(n["pos"]) == 3) or not n.get("radius"):
                    errs.append(f"{tag}: node '{n.get('id')}' needs pos [x,y,z] and radius")
        if sh == "loft":
            secs = p.get("sections", [])
            if len(secs) < 2:
                errs.append(f"{tag}: loft needs >= 2 sections")
            for sc in secs:
                if not (isinstance(sc.get("pos"), list) and len(sc["pos"]) == 3 and sc.get("radius")):
                    errs.append(f"{tag}: each loft section needs pos [x,y,z] and radius")
        if sh == "lathe" and len(p.get("profile", [])) < 2:
            errs.append(f"{tag}: lathe needs >= 2 profile points")
        if sh == "procedural_mesh" and not (isinstance(p.get("builder"), str) and p["builder"].strip()):
            errs.append(f"{tag}: procedural_mesh needs non-empty string 'builder'")
        if p.get("material") and p["material"] not in mats:
            errs.append(f"{tag}: material '{p['material']}' not in plan.materials")
        for key in ("location", "rotation_deg", "scale", "size"):
            if key in p:
                v = p[key]
                if not (isinstance(v, (list, tuple)) and len(v) == 3 and all(isinstance(x, (int, float)) and math.isfinite(x) for x in v)):
                    errs.append(f"{tag}: '{key}' must be 3 finite numbers")
        for key in ("radius", "radius1", "depth"):
            if key in p and not (isinstance(p[key], (int, float)) and p[key] > 0):
                if not (key == "radius1" and p[key] == 0):
                    errs.append(f"{tag}: '{key}' must be > 0")
        if "segments" in p and (not isinstance(p["segments"], int) or p["segments"] < 3):
            errs.append(f"{tag}: segments must be an integer >= 3")
        for v in p.get("location", []):
            if isinstance(v, (int, float)) and abs(v) > 200:
                warns.append(f"{tag}: location {v} m is very large; check units")
    if not plan.get("parts"):
        errs.append("plan has no parts")
    if plan.get("units", "m") != "m":
        warns.append("units is not 'm'; the builder assumes metres")
    return errs, warns

# ---------- estimates ----------
def _part_tris(p):
    sh = p["shape"]; seg = p.get("segments", 16)
    if sh == "box":
        t = 12
    elif sh in ("cylinder", "cone"):
        t = seg * 2 + 2 * max(seg - 2, 1) if sh == "cylinder" else seg + max(seg - 2, 1) + (seg if p.get("radius2", 0) else 0)
    elif sh == "sphere":
        rings = p.get("rings", 8); t = seg * (rings - 1) * 2
    elif sh == "prism":
        n = len(p["points"]); t = n * 2 + 2 * (n - 2)
    elif sh == "skin":
        ids = len(p["nodes"]); ed = len(p["edges"])
        quads = 4 * ed + 6 * (ids - ed + 1 if ids > ed else 1) + 2 * ids
        t = quads * (4 ** p.get("subdiv", 2)) * 2
    elif sh == "loft":
        t = seg * (len(p["sections"]) - 1) * 2 + (2 * (seg - 2) if p.get("caps", True) else 0)
    elif sh == "anime_body":
        t = 14000
    elif sh == "procedural_mesh":
        t = int(p.get("est_tris", 2400))
    else:
        t = seg * (len(p["profile"]) - 1) * 2
    b = p.get("bevel")
    if b:
        bs = p.get("bevel_segments", 2)
        t += (3 * bs * t) if sh in ("box", "prism") else (4 * bs * seg)
    m = p.get("mirror")
    if m:
        t *= 2 ** len(m)
    a = p.get("array")
    if a:
        t *= a.get("count", 1)
    return t

def estimate(plan):
    per = {p["name"]: _part_tris(p) for p in plan["parts"] if p.get("shape") in SHAPES}
    return per, sum(per.values())

# ---------- rig helper ----------
def bones_from_skin(part):
    """Directed bones from a skin graph: a root bone at the root node plus one bone per edge, oriented away from root."""
    pos = {n["id"]: n["pos"] for n in part["nodes"]}
    adj = {}
    for a, b in part["edges"]:
        adj.setdefault(a, []).append(b); adj.setdefault(b, []).append(a)
    root = part.get("root", part["nodes"][0]["id"])
    rp = pos[root]
    bones = [{"name": root, "head": list(rp), "tail": [rp[0], rp[1], round(rp[2] + 0.08, 4)], "parent": None}]
    seen, stack = {root}, [root]
    while stack:
        cur = stack.pop()
        for nxt in adj.get(cur, []):
            if nxt in seen:
                continue
            seen.add(nxt); stack.append(nxt)
            bones.append({"name": nxt, "head": list(pos[cur]), "tail": list(pos[nxt]), "parent": cur})
    return bones

# ---------- summary ----------
def summarize(plan):
    per, total = estimate(plan)
    L = [f"# Model plan: {plan['name']}", "",
         f"**Style:** {plan.get('style', '-')}  |  **Shading:** {plan.get('shading', 'smooth')}  |  **Budget:** {plan.get('budget_tris', '-')} tris",
         f"**Rough estimated tris:** {total} ({'within' if not plan.get('budget_tris') or total <= plan['budget_tris'] else 'OVER'} budget)", "",
         "## Parts", "| Part | Shape | Material | Key dimensions | ~Tris |", "|---|---|---|---|---|"]
    for p in plan["parts"]:
        dims = ", ".join(f"{k}={p[k]}" for k in ("size", "radius", "radius1", "depth", "segments") if k in p)
        L.append(f"| {p['name']} | {p['shape']} | {p.get('material', '-')} | {dims} | {per.get(p['name'], '?')} |")
    L += ["", "## Materials"] + [f"- **{k}**: {v}" for k, v in plan.get("materials", {}).items()]
    L += ["", "## References (add URL + what each is used for)"]
    L += [f"- {r.get('url', '')} - {r.get('note', '')}" for r in plan.get("references", [])] or ["- (none yet)"]
    L += ["", "## Steps", "1. Validate plan  2. Build in Blender  3. Audit mesh  4. Render previews and compare to references",
          "5. Adjust parameters (max 3 rounds)  6. Export and check scale/orientation in the engine", "",
          "## Assumptions and uncertainties", "- (list anything guessed, e.g. dimensions not found in a source)"]
    return "\n".join(L)

def _coerce(v):
    try:
        return int(v)
    except ValueError:
        try:
            return float(v)
        except ValueError:
            return v

def main(argv=None):
    ap = argparse.ArgumentParser()
    sub = ap.add_subparsers(dest="cmd", required=True)
    sub.add_parser("list-presets")
    m = sub.add_parser("make"); m.add_argument("preset"); m.add_argument("params", nargs="*"); m.add_argument("-o", "--out", default="plan.json")
    for c in ("validate", "estimate", "summarize"):
        s = sub.add_parser(c); s.add_argument("plan")
    a = ap.parse_args(argv)
    if a.cmd == "list-presets":
        import inspect
        for n, f in PRESETS.items():
            print(n, str(inspect.signature(f)), "-", (inspect.getdoc(f) or "").split("\n")[0])
        return 0
    if a.cmd == "make":
        if a.preset not in PRESETS:
            print("unknown preset", a.preset); return 2
        kw = dict(x.split("=", 1) for x in a.params)
        plan = PRESETS[a.preset](**{k: _coerce(v) for k, v in kw.items()})
        json.dump(plan, open(a.out, "w"), indent=2); print("wrote", a.out); return 0
    plan = json.load(open(a.plan))
    if a.cmd == "validate":
        e, w = validate(plan)
        for x in e: print("ERROR:", x)
        for x in w: print("WARN:", x)
        print("valid" if not e else f"{len(e)} error(s)"); return 1 if e else 0
    if a.cmd == "estimate":
        per, tot = estimate(plan)
        for k, v in per.items(): print(f"{k}: ~{v}")
        print(f"TOTAL ~{tot} tris (rough estimate; the build script reports the real count)"); return 0
    if a.cmd == "summarize":
        print(summarize(plan)); return 0

if __name__ == "__main__":
    sys.exit(main())
