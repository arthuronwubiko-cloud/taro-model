"""Shared helpers/materials for plan presets (pure Python)."""

MATS = {
    "wood":   {"color": [0.45, 0.28, 0.13], "metallic": 0.0, "roughness": 0.8},
    "dark_wood": {"color": [0.22, 0.13, 0.07], "metallic": 0.0, "roughness": 0.85},
    "steel":  {"color": [0.65, 0.67, 0.72], "metallic": 1.0, "roughness": 0.35},
    "iron":   {"color": [0.25, 0.26, 0.28], "metallic": 1.0, "roughness": 0.55},
    "gold":   {"color": [0.95, 0.75, 0.25], "metallic": 1.0, "roughness": 0.3},
    "leather": {"color": [0.3, 0.17, 0.1], "metallic": 0.0, "roughness": 0.7},
    "stone":  {"color": [0.5, 0.5, 0.48], "metallic": 0.0, "roughness": 0.95},
    "leaf":   {"color": [0.15, 0.45, 0.15], "metallic": 0.0, "roughness": 0.9},
    "plaster": {"color": [0.85, 0.8, 0.7], "metallic": 0.0, "roughness": 0.9},
    "roof":   {"color": [0.55, 0.2, 0.15], "metallic": 0.0, "roughness": 0.85},
    "glass_warm": {"color": [1.0, 0.85, 0.5], "metallic": 0.0, "roughness": 0.2},
    "clay": {"color": [0.62, 0.6, 0.57], "metallic": 0.0, "roughness": 0.9},
    "skin_light": {"color": [0.90, 0.72, 0.62], "metallic": 0.0, "roughness": 0.6},
    "skin_medium": {"color": [0.78, 0.58, 0.44], "metallic": 0.0, "roughness": 0.6},
    "skin_tan": {"color": [0.62, 0.42, 0.30], "metallic": 0.0, "roughness": 0.6},
    "skin_brown": {"color": [0.42, 0.27, 0.19], "metallic": 0.0, "roughness": 0.6},
    "skin_dark": {"color": [0.25, 0.16, 0.12], "metallic": 0.0, "roughness": 0.6},
    "skin_green": {"color": [0.35, 0.55, 0.25], "metallic": 0.0, "roughness": 0.65},
    "fur_grey": {"color": [0.45, 0.45, 0.47], "metallic": 0.0, "roughness": 0.95},
    "fur_brown": {"color": [0.35, 0.22, 0.12], "metallic": 0.0, "roughness": 0.95},
    "scale_green": {"color": [0.12, 0.38, 0.2], "metallic": 0.1, "roughness": 0.5},
    "scale_red": {"color": [0.6, 0.1, 0.08], "metallic": 0.1, "roughness": 0.5},
    "bone": {"color": [0.85, 0.82, 0.72], "metallic": 0.0, "roughness": 0.7},
    "cloth_red": {"color": [0.6, 0.12, 0.1], "metallic": 0.0, "roughness": 0.95},
    "cloth_blue": {"color": [0.16, 0.25, 0.48], "metallic": 0.0, "roughness": 0.88},
    "cloth_brown": {"color": [0.34, 0.22, 0.14], "metallic": 0.0, "roughness": 0.88},
    "chitin": {"color": [0.11, 0.10, 0.14], "metallic": 0.18, "roughness": 0.34},
    "brass": {"color": [0.82, 0.62, 0.24], "metallic": 0.92, "roughness": 0.30},
    "eye_beast": {"color": [0.95, 0.62, 0.10], "metallic": 0.0, "roughness": 0.12, "emission": [0.95, 0.52, 0.08], "emission_strength": 1.4},
    "eye_slit": {"color": [0.92, 0.78, 0.12], "metallic": 0.0, "roughness": 0.10, "emission": [0.96, 0.65, 0.10], "emission_strength": 1.6},
    "rope": {"color": [0.6, 0.5, 0.3], "metallic": 0.0, "roughness": 0.95},
    "flame": {"color": [1.0, 0.5, 0.1], "metallic": 0.0, "roughness": 0.5, "emission": [1.0, 0.52, 0.10], "emission_strength": 2.4},
}


APEX_RARITY_PALETTES = {
    "common": {
        "label": "Common",
        "primary": {"color": [0.62, 0.65, 0.70], "metallic": 0.90, "roughness": 0.38},
        "secondary": {"color": [0.36, 0.24, 0.14], "metallic": 0.02, "roughness": 0.78},
        "trim": {"color": [0.32, 0.34, 0.37], "metallic": 0.85, "roughness": 0.48},
        "accent": {"color": [0.76, 0.78, 0.82], "metallic": 0.65, "roughness": 0.35},
    },
    "rare": {
        "label": "Rare",
        "primary": {"color": [0.18, 0.54, 0.95], "metallic": 0.88, "roughness": 0.28, "emission": [0.18, 0.54, 0.95], "emission_strength": 0.35},
        "secondary": {"color": [0.16, 0.20, 0.28], "metallic": 0.10, "roughness": 0.62},
        "trim": {"color": [0.84, 0.88, 0.94], "metallic": 0.85, "roughness": 0.24},
        "accent": {"color": [0.28, 0.78, 1.00], "metallic": 0.45, "roughness": 0.20, "emission": [0.28, 0.78, 1.00], "emission_strength": 0.90},
    },
    "epic": {
        "label": "Epic",
        "primary": {"color": [0.14, 0.12, 0.22], "metallic": 0.92, "roughness": 0.24, "emission": [0.58, 0.24, 0.94], "emission_strength": 0.60},
        "secondary": {"color": [0.12, 0.10, 0.16], "metallic": 0.08, "roughness": 0.58},
        "trim": {"color": [0.68, 0.32, 0.96], "metallic": 0.82, "roughness": 0.22, "emission": [0.68, 0.32, 0.96], "emission_strength": 1.35},
        "accent": {"color": [0.82, 0.42, 1.00], "metallic": 0.25, "roughness": 0.16, "emission": [0.82, 0.42, 1.00], "emission_strength": 1.80},
    },
    "legendary": {
        "label": "Legendary",
        "primary": {"color": [0.96, 0.76, 0.22], "metallic": 0.96, "roughness": 0.18, "emission": [0.96, 0.72, 0.18], "emission_strength": 0.85},
        "secondary": {"color": [0.24, 0.10, 0.10], "metallic": 0.12, "roughness": 0.48},
        "trim": {"color": [0.96, 0.92, 0.82], "metallic": 0.88, "roughness": 0.18, "emission": [0.98, 0.84, 0.36], "emission_strength": 1.40},
        "accent": {"color": [1.00, 0.84, 0.28], "metallic": 0.65, "roughness": 0.14, "emission": [1.00, 0.84, 0.28], "emission_strength": 2.10},
    },
    "mythic": {
        "label": "Mythic",
        "primary": {"color": [0.10, 0.08, 0.12], "metallic": 0.95, "roughness": 0.16, "emission": [0.94, 0.16, 0.26], "emission_strength": 1.25},
        "secondary": {"color": [0.16, 0.06, 0.08], "metallic": 0.20, "roughness": 0.44},
        "trim": {"color": [0.92, 0.18, 0.28], "metallic": 0.90, "roughness": 0.16, "emission": [0.96, 0.18, 0.28], "emission_strength": 2.20},
        "accent": {"color": [1.00, 0.24, 0.34], "metallic": 0.40, "roughness": 0.12, "emission": [1.00, 0.24, 0.34], "emission_strength": 3.00},
    },
}

MOB_VARIANT_PALETTES = {
    "native": None,  # Keep species/preset default natural colors
    "cobalt": {
        "label": "Cobalt",
        "primary": {"color": [0.24, 0.48, 0.78], "metallic": 0.15, "roughness": 0.60},
        "secondary": {"color": [0.58, 0.82, 0.96], "metallic": 0.20, "roughness": 0.45, "emission": [0.22, 0.68, 0.98], "emission_strength": 0.35},
        "eye": {"color": [0.35, 0.92, 1.00], "metallic": 0.0, "roughness": 0.18, "emission": [0.35, 0.92, 1.00], "emission_strength": 1.80},
    },
    "void": {
        "label": "Void",
        "primary": {"color": [0.13, 0.11, 0.22], "metallic": 0.22, "roughness": 0.52},
        "secondary": {"color": [0.66, 0.28, 0.95], "metallic": 0.35, "roughness": 0.36, "emission": [0.66, 0.28, 0.95], "emission_strength": 1.15},
        "eye": {"color": [0.88, 0.38, 1.00], "metallic": 0.0, "roughness": 0.15, "emission": [0.88, 0.38, 1.00], "emission_strength": 2.20},
    },
    "gilded": {
        "label": "Gilded",
        "primary": {"color": [0.76, 0.66, 0.46], "metallic": 0.42, "roughness": 0.42},
        "secondary": {"color": [0.96, 0.76, 0.24], "metallic": 0.88, "roughness": 0.24, "emission": [0.96, 0.76, 0.24], "emission_strength": 1.10},
        "eye": {"color": [1.00, 0.88, 0.32], "metallic": 0.0, "roughness": 0.15, "emission": [1.00, 0.88, 0.32], "emission_strength": 2.40},
    },
    "heirloom": {
        "label": "Heirloom",
        "primary": {"color": [0.09, 0.08, 0.11], "metallic": 0.35, "roughness": 0.40},
        "secondary": {"color": [0.94, 0.16, 0.24], "metallic": 0.60, "roughness": 0.25, "emission": [0.94, 0.16, 0.24], "emission_strength": 1.85},
        "eye": {"color": [1.00, 0.22, 0.30], "metallic": 0.0, "roughness": 0.12, "emission": [1.00, 0.22, 0.30], "emission_strength": 3.00},
    },
}


def apply_apex_rarity_to_plan(plan, rarity="common"):
    """Apply an Apex-style 60/30/10 rarity colorway (common/rare/epic/legendary/mythic) to plan materials."""
    key = str(rarity or "common").lower()
    if key not in APEX_RARITY_PALETTES:
        raise ValueError(f"rarity must be one of {sorted(APEX_RARITY_PALETTES)}, got {rarity!r}")
    pal = APEX_RARITY_PALETTES[key]
    plan["rarity"] = key
    if key == "common":
        return plan
    role_map = {
        "steel": "primary", "iron": "trim", "gold": "accent", "brass": "accent", "leather": "secondary",
        "wood": "secondary", "dark_wood": "secondary", "rope": "accent", "bone": "accent",
        "glass_warm": "accent", "flame": "accent", "cloth_red": "accent", "cloth_blue": "secondary",
        "cloth_brown": "secondary", "stone": "primary", "plaster": "secondary", "leaf": "accent", "roof": "trim",
    }
    mats = plan.get("materials", {})
    for mname in list(mats.keys()):
        role = role_map.get(mname)
        if role and role in pal:
            mats[mname] = dict(pal[role])
    return plan


def apply_mob_variant_to_plan(plan, variant="native"):
    """Apply an Apex-inspired creature color variation (native/cobalt/void/gilded/heirloom) to plan materials."""
    key = str(variant or "native").lower()
    if key not in MOB_VARIANT_PALETTES:
        raise ValueError(f"variant must be one of {sorted(MOB_VARIANT_PALETTES)}, got {variant!r}")
    plan["variant"] = key
    pal = MOB_VARIANT_PALETTES[key]
    if pal is None:
        return plan
    role_map = {
        "fur_grey": "primary", "fur_brown": "primary", "scale_green": "primary",
        "skin_green": "primary", "iron": "primary", "chitin": "primary",
        "scale_red": "secondary", "bone": "secondary", "wood": "secondary",
        "cloth_brown": "secondary", "leather": "secondary", "brass": "secondary",
        "glass_warm": "eye", "eye_beast": "eye", "eye_slit": "eye", "gold": "secondary",
    }
    mats = plan.get("materials", {})
    for mname in list(mats.keys()):
        role = role_map.get(mname)
        if role and role in pal:
            mats[mname] = dict(pal[role])
    return plan


def _part(name, shape, material, loc=(0, 0, 0), **kw):
    d = {"name": name, "shape": shape, "material": material, "location": [round(c, 4) for c in loc]}
    d.update(kw)
    return d


def _plan(name, style, budget, mats, parts, shading="smooth", note="", **extra):
    p = {"name": name, "style": style, "units": "m", "budget_tris": budget,
         "shading": shading, "notes": note, "references": [],
         "materials": {m: dict(MATS[m]) for m in mats}, "parts": parts,
         "export": {"format": "glb"}, "preview": {"views": ["front", "side", "three_quarter"], "res": 512}}
    p.update(extra)
    return p


# short part constructors
def box(name, mat, loc, size, **k):
    return _part(name, "box", mat, loc, size=[round(s, 4) for s in size], **k)

def cyl(name, mat, loc, r, d, seg=10, **k):
    return _part(name, "cylinder", mat, loc, radius=round(r, 4), depth=round(d, 4), segments=seg, **k)

def sph(name, mat, loc, r, seg=10, rings=6, **k):
    return _part(name, "sphere", mat, loc, radius=round(r, 4), segments=seg, rings=rings, **k)

def cone(name, mat, loc, r1, d, r2=0.0, seg=8, **k):
    return _part(name, "cone", mat, loc, radius1=round(r1, 4), radius2=round(r2, 4), depth=round(d, 4), segments=seg, **k)

def prism(name, mat, loc, pts, depth, plane="xz", **k):
    return _part(name, "prism", mat, loc, points=[[round(a, 4), round(b, 4)] for a, b in pts], depth=round(depth, 4), plane=plane, **k)

def loft(name, mat, secs, seg=8, **k):
    """secs: list of ((x,y,z), radius or (rx,ry))."""
    return _part(name, "loft", mat, (0, 0, 0),
                 sections=[{"pos": [round(c, 4) for c in p], "radius": ([round(r, 4)] * 2 if not isinstance(r, (list, tuple)) else [round(x, 4) for x in r])} for p, r in secs],
                 segments=seg, **k)

def node(i, pos, r):
    rr = r if isinstance(r, (list, tuple)) else (r, r)
    return {"id": i, "pos": [round(c, 4) for c in pos], "radius": [round(rr[0], 4), round(rr[1], 4)]}
