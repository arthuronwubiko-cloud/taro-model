"""Presets for humans, creatures, weapons and tools (pure Python; proportions are rough heuristics,
check them against references). Z up, front faces -Y, character's left side is +X (Blender .L)."""
import math
from plan_core import MATS, _part, _plan, box, cyl, sph, cone, prism, loft, node, apply_apex_rarity_to_plan, apply_mob_variant_to_plan
import creature_builder
import weapon_prop_builder

BUILDS = {"slim": (0.85, 0.9), "average": (1.0, 1.0), "athletic": (1.1, 1.12), "heavy": (1.3, 1.2)}


def _check(value, allowed, what):
    if value not in allowed:
        raise ValueError(f"{what} must be one of {sorted(allowed)}, got {value!r}")


BODY_TYPES = ("anime_male", "anime_female")

# Calibrated 3-axis (X, Y, Z) normalized joint coordinates (as fractions of standing height H = 1.0)
# derived from the 39-figure Sketchfab Popular study:
# - anime_male: athletic heroic male (H=1.82m, 7.5 heads, leaner 0.060H neck, 1.75:1 V-taper, ~25 deg A-pose)
# - anime_female: tall adult hourglass anime female (H=1.68m, 7.6 heads, 0.54 WHR, splayed teardrop bust, ~24 deg A-pose)
PROPORTION_TABLES = {
    "anime_male": {
        "H": 1.82, "heads": 7.55, "arm_s": 0.94, "leg_s": 0.96,
        "pelvis_z": 0.496, "waist_z": 0.614, "chest_z": 0.748, "uchest_z": 0.804, "neck_z": 0.842, "head_z": 0.884,
        "pel_r": (0.080, 0.054), "waist_r": (0.071, 0.050), "chest_r": (0.099, 0.064), "neck_r": 0.029,
        "hip": (0.047, 0.002, 0.492), "thigh": (0.055, -0.003, 0.386), "knee": (0.062, -0.002, 0.275),
        "calf": (0.068, 0.011, 0.170), "ankle": (0.074, 0.012, 0.054), "foot": (0.081, -0.024, 0.022), "toe": (0.086, -0.078, 0.016),
        "clav": (0.026, 0.004, 0.814), "sh": (0.100, 0.006, 0.794), "el": (0.164, 0.014, 0.650),
        "wr": (0.222, -0.008, 0.514), "ha": (0.252, -0.016, 0.452),
    },
    "anime_female": {
        "H": 1.68, "heads": 7.65, "arm_s": 0.76, "leg_s": 0.88,
        "pelvis_z": 0.500, "waist_z": 0.618, "chest_z": 0.730, "uchest_z": 0.798, "neck_z": 0.838, "head_z": 0.882,
        "pel_r": (0.096, 0.060), "waist_r": (0.052, 0.042), "chest_r": (0.073, 0.052), "neck_r": 0.022,
        "hip": (0.050, 0.002, 0.495), "thigh": (0.055, -0.003, 0.390), "knee": (0.060, -0.002, 0.276),
        "calf": (0.064, 0.011, 0.172), "ankle": (0.068, 0.012, 0.054), "foot": (0.072, -0.022, 0.022), "toe": (0.076, -0.074, 0.016),
        "clav": (0.022, 0.004, 0.812), "sh": (0.080, 0.005, 0.792), "el": (0.136, 0.012, 0.654),
        "wr": (0.190, -0.006, 0.518), "ha": (0.218, -0.014, 0.456),
    },
}


def _humanoid(h, heads, build, body_type="anime_male"):
    """1:1 stylized anime humanoid skeleton & skin base (anime_male or anime_female)."""
    T = PROPORTION_TABLES[body_type]
    hd = h / heads
    R = h - hd
    b, cm = BUILDS[build]
    arm_s, leg_s = T["arm_s"], T["leg_s"]

    N, E = [], []
    add = lambda i, p, r: N.append(node(i, p, r))
    pt = lambda xyz, s=1: (s * xyz[0] * h, xyz[1] * h, xyz[2] * h)

    # --- Spine Chain ---
    add("pelvis",      (0,  0.004 * h, T["pelvis_z"] * h), (T["pel_r"][0] * h * b,  T["pel_r"][1] * h * b))
    add("waist",       (0,  0.000 * h, T["waist_z"] * h),  (T["waist_r"][0] * h * b, T["waist_r"][1] * h * b))
    add("chest",       (0, -0.008 * h, T["chest_z"] * h),  (T["chest_r"][0] * h * cm, T["chest_r"][1] * h * b))
    add("upper_chest", (0, -0.004 * h, T["uchest_z"] * h), (T["chest_r"][0] * 0.90 * h * cm, T["chest_r"][1] * 0.85 * h * b))
    add("neck",        (0,  0.004 * h, T["neck_z"] * h),   (T["neck_r"] * h * b, T["neck_r"] * h * b))
    add("head_base",   (0,  0.000 * h, T["head_z"] * h),   (T["neck_r"] * 0.92 * h * b, T["neck_r"] * 0.92 * h * b))
    E += [("pelvis", "waist"), ("waist", "chest"), ("chest", "upper_chest"),
          ("upper_chest", "neck"), ("neck", "head_base")]

    # --- Symmetric Limbs (.L / .R) ---
    for sfx, s in ((".L", 1), (".R", -1)):
        add("hip" + sfx,   pt(T["hip"], s),   (0.050 * leg_s * h * b, 0.052 * leg_s * h * b))
        add("thigh" + sfx, pt(T["thigh"], s), (0.045 * leg_s * h * b, 0.048 * leg_s * h * b))
        add("knee" + sfx,  pt(T["knee"], s),  (0.032 * leg_s * h * b, 0.034 * leg_s * h * b))
        add("calf" + sfx,  pt(T["calf"], s),  (0.035 * leg_s * h * b, 0.038 * leg_s * h * b))
        add("ankle" + sfx, pt(T["ankle"], s), (0.024 * leg_s * h,     0.026 * leg_s * h))
        add("foot" + sfx,  pt(T["foot"], s),  (0.028 * leg_s * h,     0.022 * leg_s * h))
        add("toe" + sfx,   pt(T["toe"], s),   (0.026 * leg_s * h,     0.016 * leg_s * h))
        E += [("pelvis", "hip" + sfx), ("hip" + sfx, "thigh" + sfx), ("thigh" + sfx, "knee" + sfx),
              ("knee" + sfx, "calf" + sfx), ("calf" + sfx, "ankle" + sfx),
              ("ankle" + sfx, "foot" + sfx), ("foot" + sfx, "toe" + sfx)]

        sh_p, el_p, wr_p, ha_p = pt(T["sh"], s), pt(T["el"], s), pt(T["wr"], s), pt(T["ha"], s)
        add("clavicle" + sfx, pt(T["clav"], s), (0.038 * arm_s * h * b, 0.038 * arm_s * h * b))
        add("shoulder" + sfx, sh_p,             (0.039 * arm_s * h * b, 0.038 * arm_s * h * b))
        add("bicep" + sfx,    tuple((sh_p[i] + el_p[i]) * 0.5 for i in range(3)), (0.033 * arm_s * h * b, 0.034 * arm_s * h * b))
        add("elbow" + sfx,    el_p,             (0.028 * arm_s * h * b, 0.029 * arm_s * h * b))
        add("forearm" + sfx,  tuple((el_p[i] + wr_p[i]) * 0.5 for i in range(3)), (0.030 * arm_s * h * b, 0.029 * arm_s * h * b))
        add("wrist" + sfx,    wr_p,             (0.021 * arm_s * h,     0.020 * arm_s * h))
        add("hand" + sfx,     ha_p,             (0.024 * arm_s * h,     0.014 * arm_s * h))
        E += [("upper_chest", "clavicle" + sfx), ("clavicle" + sfx, "shoulder" + sfx),
              ("shoulder" + sfx, "bicep" + sfx), ("bicep" + sfx, "elbow" + sfx),
              ("elbow" + sfx, "forearm" + sfx), ("forearm" + sfx, "wrist" + sfx),
              ("wrist" + sfx, "hand" + sfx)]

    body = _part("body", "skin", "__MAT__", (0, 0, 0), nodes=N, edges=[list(e) for e in E],
                 root="pelvis", subdiv=2, smooth=0.14)
    return body, hd, R


OUTFITS = ("none", "hero", "full")


def human(height=None, build="average", heads=None, skin="clay", body_type="anime_male", outfit="none"):
    """1:1 stylized anime human base mesh (anime_male or anime_female only).
    Measured pelvis height (~56%), subtle outward A-stance, A-pose angles, 5-fingered hands & pelvis-rooted rig.
    body_type: anime_male|anime_female. outfit: none|hero|full. build: slim|average|athletic|heavy."""
    _check(build, BUILDS, "build"); _check(skin, MATS, "skin")
    _check(body_type, BODY_TYPES, "body_type"); _check(outfit, OUTFITS, "outfit")
    T = PROPORTION_TABLES[body_type]
    if height is None:
        height = T["H"]
    if heads is None:
        heads = T["heads"]
    fem = (body_type == "anime_female")
    anime = True
    body, hd, R = _humanoid(height, heads, build, body_type)
    b, cm = BUILDS[build]
    sH = height / 1.82
    arm_s, leg_s = T["arm_s"], T["leg_s"]
    hx = T["hip"][0] * height / sH
    ax = T["ankle"][0] * height / sH
    nmap = {n["id"]: n["pos"] for n in body["nodes"]}

    # Continuous parametric all-quad Catmull-Clark Subdivision body mesh
    body["shape"] = "anime_body"
    body["material"] = skin
    body["body_type"] = body_type
    body["height"] = height
    body["heads"] = heads
    body["build_b"] = b
    body["build_cm"] = cm
    body["proportions"] = T
    body["subdiv"] = 1

    body_parts = [body]
    merge_names = ["body"]

    # --- Optional Layered Hero Outfit (contoured elliptical lofts hugging the body + crisp gear accents) ---
    gear = []
    mats = [skin]
    if outfit == "hero":
        mats += ["leather", "iron", "steel", "cloth_red"]
        if not fem:
            # Contoured fitted tactical vest (vertical loft uses [depth_Y, width_X] because tangent=+Z)
            gear += [
                loft("vest_shell", "leather", [
                    ([0,  0.002 * sH, 1.075 * sH], [0.118 * sH * b, 0.168 * sH * b]),
                    ([0, -0.008 * sH, 1.210 * sH], [0.132 * sH * b, 0.186 * sH * cm]),
                    ([0, -0.014 * sH, 1.345 * sH], [0.138 * sH * b, 0.202 * sH * cm]),
                    ([0, -0.004 * sH, 1.445 * sH], [0.114 * sH * b, 0.174 * sH * cm]),
                ], seg=18),
                loft("collar_wrap", "cloth_red", [
                    ([0, 0.002 * sH, 1.435 * sH], [0.112 * sH, 0.126 * sH]),
                    ([0, 0.004 * sH, 1.505 * sH], [0.094 * sH, 0.106 * sH]),
                ], seg=16),
                loft("waist_belt", "iron", [
                    ([0, 0.002 * sH, 1.015 * sH], [0.124 * sH * b, 0.172 * sH * b]),
                    ([0, 0.002 * sH, 1.075 * sH], [0.120 * sH * b, 0.168 * sH * b]),
                ], seg=18),
                box("belt_buckle", "steel", (0, -0.126 * sH * b, 1.045 * sH),
                    (0.074 * sH, 0.026 * sH, 0.056 * sH), bevel=0.008 * sH),
                box("hip_pouch_R", "leather", (-0.178 * sH * b, -0.015 * sH, 1.015 * sH),
                    (0.054 * sH, 0.084 * sH, 0.108 * sH), bevel=0.014 * sH),
                box("thigh_holster_L", "leather", (0.198 * sH * b, 0.010 * sH, 0.805 * sH),
                    (0.050 * sH, 0.082 * sH, 0.135 * sH), bevel=0.014 * sH),
            ]
        else:
            # Contoured fitted warrior bodice + sculpted hair + belt + tassets
            gear += [
                sph("hair_crown", "iron", (0, 0.016 * sH, 1.742 * sH), 1.0, seg=16, rings=10,
                    scale=[0.102 * sH, 0.118 * sH, 0.104 * sH]),
                cone("ponytail", "iron", (0, 0.138 * sH, 1.595 * sH), 0.044 * sH, 0.230 * sH, r2=0.012 * sH,
                     seg=10, rotation_deg=[-162, 0, 0]),
                loft("warrior_top", "leather", [
                    ([0, -0.010 * sH, 1.235 * sH], [0.104 * sH * b, 0.138 * sH * cm]),
                    ([0, -0.022 * sH, 1.325 * sH], [0.124 * sH * b, 0.158 * sH * cm]),
                    ([0, -0.008 * sH, 1.405 * sH], [0.102 * sH * b, 0.144 * sH * cm]),
                ], seg=18),
                sph("pauldron_L", "steel", (nmap["shoulder.L"][0] * 0.96, 0.004 * sH, 1.442 * sH), 1.0, seg=12, rings=8,
                    scale=[0.086 * sH, 0.090 * sH, 0.062 * sH], rotation_deg=[0, -18, 0]),
                loft("waist_belt", "leather", [
                    ([0, 0.004 * sH, 0.985 * sH], [0.116 * sH * b, 0.162 * sH * b]),
                    ([0, 0.004 * sH, 1.045 * sH], [0.108 * sH * b, 0.148 * sH * b]),
                ], seg=18),
                cyl("belt_medallion", "steel", (0, -0.118 * sH * b, 1.015 * sH), 0.048 * sH, 0.022 * sH,
                    seg=14, rotation_deg=[90, 0, 0]),
                box("tasset_front", "cloth_red", (0, -0.116 * sH * b, 0.850 * sH),
                    (0.148 * sH, 0.020 * sH, 0.265 * sH), rotation_deg=[-6, 0, 0], bevel=0.008 * sH),
                box("tasset_back", "cloth_red", (0, 0.120 * sH * b, 0.850 * sH),
                    (0.158 * sH, 0.020 * sH, 0.265 * sH), rotation_deg=[8, 0, 0], bevel=0.008 * sH),
            ]
        # Shared Fitted Forearm Bracers, Knee Guards & Tapered Stylized Boots (.L / .R)
        for sfx, s in (("_L", 1), ("_R", -1)):
            lsfx = ".L" if s > 0 else ".R"
            el_p, wr_p = nmap["elbow" + lsfx], nmap["wrist" + lsfx]
            fa_top = [(el_p[i] * 0.65 + wr_p[i] * 0.35) for i in range(3)]
            fa_bot = [(el_p[i] * 0.08 + wr_p[i] * 0.92) for i in range(3)]
            gear.append(loft("bracer" + sfx, "iron", [
                (fa_bot, [0.050 * arm_s * sH, 0.050 * arm_s * sH]),
                (fa_top, [0.064 * arm_s * sH, 0.064 * arm_s * sH]),
            ], seg=14))
            gear.append(box("knee_pad" + sfx, "steel", (s * (hx + 0.004) * sH, -0.070 * sH, 0.502 * sH),
                            (0.086 * leg_s * sH, 0.036 * sH, 0.092 * sH), bevel=0.014 * sH))
            # Tapered shin-cuff boots hugging ankle -> calf -> cuff
            gear.append(loft("boot_shin" + sfx, "leather", [
                ([s * ax * sH, 0.004 * sH, 0.085 * sH], [0.056 * leg_s * sH, 0.062 * leg_s * sH]),
                ([s * ax * sH, 0.016 * sH, 0.275 * sH], [0.072 * leg_s * sH, 0.078 * leg_s * sH]),
                ([s * ax * sH, 0.010 * sH, 0.395 * sH], [0.084 * leg_s * sH, 0.086 * leg_s * sH]),
            ], seg=16))
            gear.append(box("boot_sole" + sfx, "iron", (s * (ax + 0.006) * sH, -0.066 * sH, 0.042 * sH),
                            (0.124 * leg_s * sH, 0.264 * sH, 0.084 * sH), rotation_deg=[0, 0, -s * 5], bevel=0.022 * sH))
            gear.append(box("boot_strap" + sfx, "steel", (s * (ax + 0.004) * sH, -0.074 * sH, 0.090 * sH),
                            (0.128 * leg_s * sH, 0.048 * sH, 0.032 * sH), rotation_deg=[0, 0, -s * 5], bevel=0.008 * sH))

    parts = body_parts if outfit == "hero" else (body_parts + gear)
    suf = f"_{outfit}" if outfit != "none" else ""
    base_name = ("human_anime_male" if not fem else "human_anime_female") + suf
    style_mode = "hero" if outfit == "hero" else (outfit == "full")
    p = _plan(base_name,
              f"Stylized {body_type} ({outfit} outfit)",
              68000 if outfit in ("full", "hero") else 26000,
              mats, parts,
              note=f"Stylized {body_type} ({outfit} outfit): continuous all-quad Catmull-Clark Subdivision mesh, separated 5-fingered hands, arched feet, 76/90+ bone studio rig & NLA animations.",
              full_character_style=style_mode,
              sculpt_remesh=None,
              rig={
                  "type": "human_studio",
                  "source": "body",
                  "rigid": {},
                  "weight_all": True,
                  "human_spec": {
                      "fem": bool(fem),
                      "b": build,
                      "h": height,
                      "heads": heads,
                      "outfit": outfit,
                  },
              })
    if skin == "clay":
        p["materials"]["clay"] = {"color": [0.72, 0.68, 0.65], "metallic": 0.0, "roughness": 0.48}
    p["preview"] = {
        "views": ["front", "three_quarter", "side", "back", "viewer_high", "closeup", "posed"],
        "res": 768,
        "engine": "CYCLES",
        "samples": 24,
    }
    return p


def ogre(height=2.5, variant="native"):
    """Heavy humanoid brute with barrel torso, lower tusks, spiked pauldron, loincloth & 76-bone rig."""
    scale = max(0.3, float(height) / 2.45)
    parts = [
        _part("ogre_body", "procedural_mesh", "skin_green", (0, 0, 0),
              builder="creature_ogre_body", builder_scale=scale, subdiv=1),
        _part("ogre_eyes", "procedural_mesh", "eye_beast", (0, 0, 0),
              builder="creature_ogre_eyes", builder_scale=scale, subdiv=0),
        _part("ogre_fangs_claws", "procedural_mesh", "bone", (0, 0, 0),
              builder="creature_ogre_fangs_claws", builder_scale=scale, subdiv=0),
        _part("ogre_gear", "procedural_mesh", "leather", (0, 0, 0),
              builder="creature_ogre_gear", builder_scale=scale, subdiv=1),
    ]
    articulation = creature_builder.get_creature_articulation("ogre", scale)
    p = _plan(
        "ogre",
        "Heavy stylized ogre brute with barrel torso, lower tusks, spiked pauldron, loincloth & 76-bone rig",
        42000,
        ["skin_green", "leather", "bone", "eye_beast"],
        parts,
        note="Stylized ogre studio asset with 2K Cycles PBR maps, morph targets & NLA clips.",
        tex_size=2048,
        rig={"type": "creature_studio", "species": "ogre", "weight_all": True},
        articulation=articulation,
    )
    p["preview"] = {"views": ["front", "three_quarter", "side", "back", "closeup", "posed"],
                    "res": 768, "engine": "CYCLES", "samples": 24}
    return apply_mob_variant_to_plan(p, variant)


def goblin(height=1.1, variant="native"):
    """Agile humanoid trickster with swept ears, hooked nose, fitted vest & 76-bone rig."""
    scale = max(0.3, float(height) / 1.22)
    parts = [
        _part("goblin_body", "procedural_mesh", "skin_green", (0, 0, 0),
              builder="creature_goblin_body", builder_scale=scale, subdiv=1),
        _part("goblin_eyes", "procedural_mesh", "eye_beast", (0, 0, 0),
              builder="creature_goblin_eyes", builder_scale=scale, subdiv=0),
        _part("goblin_fangs_claws", "procedural_mesh", "bone", (0, 0, 0),
              builder="creature_goblin_fangs_claws", builder_scale=scale, subdiv=0),
        _part("goblin_gear", "procedural_mesh", "leather", (0, 0, 0),
              builder="creature_goblin_gear", builder_scale=scale, subdiv=1),
    ]
    articulation = creature_builder.get_creature_articulation("goblin", scale)
    p = _plan(
        "goblin",
        "Agile goblin trickster with swept ears, hooked snout, fitted vest & 76-bone rig",
        36000,
        ["skin_green", "leather", "bone", "eye_beast"],
        parts,
        note="Stylized goblin studio asset with 2K Cycles PBR maps, morph targets & NLA clips.",
        tex_size=2048,
        rig={"type": "creature_studio", "species": "goblin", "weight_all": True},
        articulation=articulation,
    )
    p["preview"] = {"views": ["front", "three_quarter", "side", "back", "closeup", "posed"],
                    "res": 768, "engine": "CYCLES", "samples": 24}
    return apply_mob_variant_to_plan(p, variant)


def quadruped(length=1.4, height=0.8, fur="fur_grey", variant="native"):
    """Dire wolf quadruped with sculpted skull, digitigrade legs, bushy tail & 44-bone rig."""
    _check(fur, MATS, "fur")
    scale = max(0.3, 0.5 * (float(length) / 1.4 + float(height) / 0.8))
    parts = [
        _part("wolf_body", "procedural_mesh", fur, (0, 0, 0),
              builder="creature_wolf_body", builder_scale=scale, subdiv=1),
        _part("wolf_jaw", "procedural_mesh", fur, (0, 0, 0),
              builder="creature_wolf_jaw", builder_scale=scale, subdiv=1),
        _part("wolf_eyes", "procedural_mesh", "eye_beast", (0, 0, 0),
              builder="creature_wolf_eyes", builder_scale=scale, subdiv=0),
        _part("wolf_fangs_claws", "procedural_mesh", "bone", (0, 0, 0),
              builder="creature_wolf_fangs_claws", builder_scale=scale, subdiv=0),
    ]
    articulation = creature_builder.get_creature_articulation("quadruped", scale)
    p = _plan(
        "quadruped",
        "Dire wolf quadruped with sculpted skull, digitigrade hindlegs, bushy tail & 44-bone rig",
        28000,
        [fur, "eye_beast", "bone"],
        parts,
        note="Stylized quadruped studio asset with 2K Cycles PBR maps, snarl/blink morphs & NLA clips.",
        tex_size=2048,
        rig={"type": "creature_studio", "species": "quadruped", "weight_all": True},
        articulation=articulation,
    )
    p["preview"] = {"views": ["front", "three_quarter", "side", "back", "closeup", "posed"],
                    "res": 768, "engine": "CYCLES", "samples": 24}
    return apply_mob_variant_to_plan(p, variant)


def dragon(body_len=2.2, wingspan=4.0, variant="native"):
    """Winged scaled drake with 64-bone skeleton, bat wing phalanges, dorsal spines & horns."""
    scale = max(0.3, 0.5 * (float(body_len) / 2.2 + float(wingspan) / 4.0))
    parts = [
        _part("dragon_body", "procedural_mesh", "scale_green", (0, 0, 0),
              builder="creature_dragon_body", builder_scale=scale, subdiv=1),
        _part("dragon_jaw", "procedural_mesh", "scale_green", (0, 0, 0),
              builder="creature_dragon_jaw", builder_scale=scale, subdiv=1),
        _part("dragon_wing_L", "procedural_mesh", "scale_red", (0, 0, 0),
              builder="creature_dragon_wing_L", builder_scale=scale, subdiv=0),
        _part("dragon_wing_R", "procedural_mesh", "scale_red", (0, 0, 0),
              builder="creature_dragon_wing_R", builder_scale=scale, subdiv=0),
        _part("dragon_horns_claws", "procedural_mesh", "bone", (0, 0, 0),
              builder="creature_dragon_horns_claws", builder_scale=scale, subdiv=0),
        _part("dragon_eyes", "procedural_mesh", "eye_slit", (0, 0, 0),
              builder="creature_dragon_eyes", builder_scale=scale, subdiv=0),
    ]
    articulation = creature_builder.get_creature_articulation("dragon", scale)
    p = _plan(
        "dragon",
        "Winged scaled drake with articulated 64-bone skeleton, bat wing phalanges, dorsal spines & horns",
        48000,
        ["scale_green", "scale_red", "bone", "eye_slit"],
        parts,
        note="Stylized dragon studio asset with 2K Cycles PBR maps, roar/blink morphs & NLA clips.",
        tex_size=2048,
        rig={"type": "creature_studio", "species": "dragon", "weight_all": True},
        articulation=articulation,
    )
    p["preview"] = {"views": ["front", "three_quarter", "side", "back", "closeup", "posed"],
                    "res": 768, "engine": "CYCLES", "samples": 24}
    return apply_mob_variant_to_plan(p, variant)


def serpent(length=3.0, radius=0.12, variant="native"):
    """Coiled striking viper with diamond skull, flared hood, forked tongue & 28-bone rig."""
    scale = max(0.3, float(length) / 3.0)
    parts = [
        _part("serpent_body", "procedural_mesh", "scale_green", (0, 0, 0),
              builder="creature_serpent_body", builder_scale=scale, subdiv=1),
        _part("serpent_jaw", "procedural_mesh", "scale_green", (0, 0, 0),
              builder="creature_serpent_jaw", builder_scale=scale, subdiv=1),
        _part("serpent_eyes", "procedural_mesh", "eye_slit", (0, 0, 0),
              builder="creature_serpent_eyes", builder_scale=scale, subdiv=0),
        _part("serpent_fangs_tongue", "procedural_mesh", "bone", (0, 0, 0),
              builder="creature_serpent_fangs_tongue", builder_scale=scale, subdiv=0),
    ]
    articulation = creature_builder.get_creature_articulation("serpent", scale)
    p = _plan(
        "serpent",
        "Coiled striking viper with diamond skull, flared hood, forked tongue & 28-bone rig",
        24000,
        ["scale_green", "eye_slit", "bone"],
        parts,
        note="Stylized serpent studio asset with 2K Cycles PBR maps, strike_gape/hood_flare morphs & NLA clips.",
        tex_size=2048,
        rig={"type": "creature_studio", "species": "serpent", "weight_all": True},
        articulation=articulation,
    )
    p["preview"] = {"views": ["front", "three_quarter", "side", "back", "closeup", "posed"],
                    "res": 768, "engine": "CYCLES", "samples": 24}
    return apply_mob_variant_to_plan(p, variant)


def spider(size=0.5, variant="native"):
    """Chitinous giant arachnid with segmented prosoma/abdomen, 8 arched legs, 8 eyes & 44-bone rig."""
    scale = max(0.3, float(size) / 0.5)
    parts = [
        _part("spider_body", "procedural_mesh", "chitin", (0, 0, 0),
              builder="creature_spider_body", builder_scale=scale, subdiv=1),
        _part("spider_legs", "procedural_mesh", "chitin", (0, 0, 0),
              builder="creature_spider_legs", builder_scale=scale, subdiv=1),
        _part("spider_chelicerae", "procedural_mesh", "chitin", (0, 0, 0),
              builder="creature_spider_chelicerae", builder_scale=scale, subdiv=1),
        _part("spider_fangs", "procedural_mesh", "bone", (0, 0, 0),
              builder="creature_spider_fangs", builder_scale=scale, subdiv=0),
        _part("spider_eyes", "procedural_mesh", "eye_beast", (0, 0, 0),
              builder="creature_spider_eyes", builder_scale=scale, subdiv=0),
    ]
    articulation = creature_builder.get_creature_articulation("spider", scale)
    p = _plan(
        "spider",
        "Chitinous giant arachnid with segmented prosoma/abdomen, 8 arched jointed legs, 8 eyes & 44-bone rig",
        28000,
        ["chitin", "bone", "eye_beast"],
        parts,
        note="Stylized spider studio asset with 2K Cycles PBR maps, fang_spread/abdomen_pulse morphs & tripod gait NLA clips.",
        tex_size=2048,
        rig={"type": "creature_studio", "species": "spider", "weight_all": True},
        articulation=articulation,
    )
    p["preview"] = {"views": ["front", "three_quarter", "side", "back", "closeup", "posed"],
                    "res": 768, "engine": "CYCLES", "samples": 24}
    return apply_mob_variant_to_plan(p, variant)


# ---------------- weapons ----------------
def axe(handle=0.9, blade=0.2, rarity="common"):
    """Single-handed bearded axe."""
    bp = {"handle": handle, "blade": blade}
    p = _plan("axe", "stylized bearded battle axe", 8000, ["wood", "steel", "iron"], [
        _part("axe_haft", "procedural_mesh", "wood", (0, 0, 0), builder="axe_haft", builder_params=bp),
        _part("axe_blade", "procedural_mesh", "steel", (0, 0, 0), builder="axe_blade", builder_params=bp),
        _part("axe_socket", "procedural_mesh", "iron", (0, 0, 0), builder="axe_socket", builder_params=bp),
    ])
    return apply_apex_rarity_to_plan(p, rarity)


def war_hammer(handle=1.0, rarity="common"):
    """Two-handed war hammer with armor-piercing beak."""
    bp = {"handle": handle}
    p = _plan("war_hammer", "stylized war hammer with chamfered anvil face & beak", 8000, ["wood", "iron", "steel"], [
        _part("wh_haft", "procedural_mesh", "wood", (0, 0, 0), builder="wh_haft", builder_params=bp),
        _part("wh_head", "procedural_mesh", "steel", (0, 0, 0), builder="wh_head", builder_params=bp),
        _part("wh_spike", "procedural_mesh", "iron", (0, 0, 0), builder="wh_spike", builder_params=bp),
    ])
    return apply_apex_rarity_to_plan(p, rarity)


def mace(handle=0.7, rarity="common"):
    """Flanged gothic mace."""
    bp = {"handle": handle}
    p = _plan("mace", "stylized 6-flanged gothic mace", 8000, ["wood", "iron", "steel"], [
        _part("mace_haft", "procedural_mesh", "wood", (0, 0, 0), builder="mace_haft", builder_params=bp),
        _part("mace_core", "procedural_mesh", "iron", (0, 0, 0), builder="mace_core", builder_params=bp),
        _part("mace_flanges", "procedural_mesh", "steel", (0, 0, 0), builder="mace_flanges", builder_params=bp),
    ])
    return apply_apex_rarity_to_plan(p, rarity)


def spear(length=2.0, rarity="common"):
    """Spear with leaf blade and iron collar."""
    bp = {"length": length}
    p = _plan("spear", "stylized leaf-bladed spear with collar & butt spike", 6000, ["wood", "steel", "iron"], [
        _part("spear_shaft", "procedural_mesh", "wood", (0, 0, 0), builder="spear_shaft", builder_params=bp),
        _part("spear_tip", "procedural_mesh", "steel", (0, 0, 0), builder="spear_tip", builder_params=bp),
        _part("spear_socket", "procedural_mesh", "iron", (0, 0, 0), builder="spear_socket", builder_params=bp),
    ])
    return apply_apex_rarity_to_plan(p, rarity)


def dagger(blade_len=0.25, rarity="common"):
    """Short stiletto dagger."""
    bp = {"blade_len": blade_len}
    p = _plan("dagger", "stylized diamond-section dagger", 6000, ["steel", "gold", "leather"], [
        _part("dagger_blade", "procedural_mesh", "steel", (0, 0, 0), builder="dagger_blade", builder_params=bp),
        _part("dagger_guard", "procedural_mesh", "gold", (0, 0, 0), builder="dagger_guard", builder_params=bp),
        _part("dagger_grip", "procedural_mesh", "leather", (0, 0, 0), builder="dagger_grip", builder_params=bp),
    ])
    return apply_apex_rarity_to_plan(p, rarity)


def bow(height=1.5, draw=0.18, rarity="common"):
    """Recurve bow with flexing limbs, drawstring morph & draw_hold NLA animation."""
    bp = {"height": height, "draw": draw}
    parts = [
        _part("bow_limb_upper", "procedural_mesh", "wood", (0, 0, 0), builder="bow_limb_upper", builder_params=bp),
        _part("bow_limb_lower", "procedural_mesh", "wood", (0, 0, 0), builder="bow_limb_lower", builder_params=bp),
        _part("bow_riser", "procedural_mesh", "wood", (0, 0, 0), builder="bow_riser", builder_params=bp),
        _part("bow_handle_grip", "procedural_mesh", "leather", (0, 0, 0), builder="bow_handle_grip", builder_params=bp),
        _part("bow_string", "procedural_mesh", "rope", (0, 0, 0), builder="bow_string", builder_params=bp),
    ]
    articulation = weapon_prop_builder.get_mechanical_articulation("bow", bp)
    p = _plan("bow", "stylized articulated recurve bow with flexing limbs", 10000, ["wood", "leather", "rope"], parts,
              rig={"type": "mechanical", "weight_all": True}, articulation=articulation)
    p["preview"] = {"views": ["front", "three_quarter", "side", "posed"], "res": 768, "engine": "CYCLES", "samples": 24}
    return apply_apex_rarity_to_plan(p, rarity)


def crossbow(width=0.6, rarity="common"):
    """Stylized crossbow with prods, bolt rail, stirrup & cock_load NLA clip."""
    bp = {"width": width}
    parts = [
        _part("crossbow_stock", "procedural_mesh", "wood", (0, 0, 0), builder="crossbow_stock", builder_params=bp),
        _part("crossbow_bolt_rail", "procedural_mesh", "iron", (0, 0, 0), builder="crossbow_bolt_rail", builder_params=bp),
        _part("crossbow_prod_L", "procedural_mesh", "steel", (0, 0, 0), builder="crossbow_prod_L", builder_params=bp),
        _part("crossbow_prod_R", "procedural_mesh", "steel", (0, 0, 0), builder="crossbow_prod_R", builder_params=bp),
        _part("crossbow_string", "procedural_mesh", "rope", (0, 0, 0), builder="crossbow_string", builder_params=bp),
        _part("crossbow_trigger", "procedural_mesh", "iron", (0, 0, 0), builder="crossbow_trigger", builder_params=bp),
        _part("crossbow_stirrup", "procedural_mesh", "iron", (0, 0, 0), builder="crossbow_stirrup", builder_params=bp),
    ]
    articulation = weapon_prop_builder.get_mechanical_articulation("crossbow", bp)
    p = _plan("crossbow", "stylized articulated heavy crossbow", 12000, ["wood", "steel", "rope", "iron"], parts,
              rig={"type": "mechanical", "weight_all": True}, articulation=articulation)
    p["preview"] = {"views": ["front", "three_quarter", "side", "posed"], "res": 768, "engine": "CYCLES", "samples": 24}
    return apply_apex_rarity_to_plan(p, rarity)


def staff(height=1.8, rarity="common"):
    """Wizard staff with orbiting gimbal rings, crystal orb & cast_spin animation."""
    bp = {"height": height}
    parts = [
        _part("staff_shaft", "procedural_mesh", "wood", (0, 0, 0), builder="staff_shaft", builder_params=bp),
        _part("staff_wrap", "procedural_mesh", "leather", (0, 0, 0), builder="staff_wrap", builder_params=bp),
        _part("staff_crown", "procedural_mesh", "gold", (0, 0, 0), builder="staff_crown", builder_params=bp),
        _part("staff_orb", "procedural_mesh", "glass_warm", (0, 0, 0), builder="staff_orb", builder_params=bp),
        _part("staff_ring_inner", "procedural_mesh", "gold", (0, 0, 0), builder="staff_ring_inner", builder_params=bp),
        _part("staff_ring_outer", "procedural_mesh", "gold", (0, 0, 0), builder="staff_ring_outer", builder_params=bp),
    ]
    articulation = weapon_prop_builder.get_mechanical_articulation("staff", bp)
    p = _plan("staff", "stylized arcane gimbal staff", 12000, ["wood", "leather", "glass_warm", "gold"], parts,
              rig={"type": "mechanical", "weight_all": True}, articulation=articulation)
    p["preview"] = {"views": ["front", "three_quarter", "side", "posed"], "res": 768, "engine": "CYCLES", "samples": 24}
    return apply_apex_rarity_to_plan(p, rarity)


def flintlock_pistol(rarity="common"):
    """Stylized articulated flintlock pistol with hammer, frizzen, trigger & ramrod."""
    bp = {}
    parts = [
        _part("pistol_stock", "procedural_mesh", "wood", (0, 0, 0), builder="pistol_stock", builder_params=bp),
        _part("pistol_barrel", "procedural_mesh", "iron", (0, 0, 0), builder="pistol_barrel", builder_params=bp),
        _part("pistol_lockplate", "procedural_mesh", "steel", (0, 0, 0), builder="pistol_lockplate", builder_params=bp),
        _part("pistol_hammer", "procedural_mesh", "iron", (0, 0, 0), builder="pistol_hammer", builder_params=bp),
        _part("pistol_frizzen", "procedural_mesh", "steel", (0, 0, 0), builder="pistol_frizzen", builder_params=bp),
        _part("pistol_trigger", "procedural_mesh", "gold", (0, 0, 0), builder="pistol_trigger", builder_params=bp),
        _part("pistol_ramrod", "procedural_mesh", "brass", (0, 0, 0), builder="pistol_ramrod", builder_params=bp),
    ]
    articulation = weapon_prop_builder.get_mechanical_articulation("flintlock_pistol", bp)
    p = _plan("flintlock_pistol", "stylized articulated flintlock pistol", 12000, ["wood", "iron", "steel", "gold", "brass"], parts,
              rig={"type": "mechanical", "weight_all": True}, articulation=articulation)
    p["preview"] = {"views": ["front", "three_quarter", "side", "posed"], "res": 768, "engine": "CYCLES", "samples": 24}
    return apply_apex_rarity_to_plan(p, rarity)


def blaster(rarity="common"):
    """Articulated sci-fi blaster with sliding bolt, venting gills & plasma cell."""
    bp = {}
    parts = [
        _part("blaster_body", "procedural_mesh", "iron", (0, 0, 0), builder="blaster_body", builder_params=bp),
        _part("blaster_grip", "procedural_mesh", "leather", (0, 0, 0), builder="blaster_grip", builder_params=bp),
        _part("blaster_barrel", "procedural_mesh", "steel", (0, 0, 0), builder="blaster_barrel", builder_params=bp),
        _part("blaster_slide", "procedural_mesh", "steel", (0, 0, 0), builder="blaster_slide", builder_params=bp),
        _part("blaster_vents", "procedural_mesh", "brass", (0, 0, 0), builder="blaster_vents", builder_params=bp),
        _part("blaster_cell", "procedural_mesh", "glass_warm", (0, 0, 0), builder="blaster_cell", builder_params=bp),
        _part("blaster_trigger", "procedural_mesh", "steel", (0, 0, 0), builder="blaster_trigger", builder_params=bp),
    ]
    articulation = weapon_prop_builder.get_mechanical_articulation("blaster", bp)
    p = _plan("blaster", "stylized articulated energy blaster", 12000, ["iron", "leather", "steel", "brass", "glass_warm"], parts,
              rig={"type": "mechanical", "weight_all": True}, articulation=articulation)
    p["preview"] = {"views": ["front", "three_quarter", "side", "posed"], "res": 768, "engine": "CYCLES", "samples": 24}
    return apply_apex_rarity_to_plan(p, rarity)


# ---------------- tools ----------------
def hammer(handle=0.35, rarity="common"):
    """Claw hammer."""
    bp = {"handle": handle}
    p = _plan("hammer", "stylized contoured claw hammer", 6000, ["wood", "steel"], [
        _part("hammer_handle", "procedural_mesh", "wood", (0, 0, 0), builder="hammer_handle", builder_params=bp),
        _part("hammer_head", "procedural_mesh", "steel", (0, 0, 0), builder="hammer_head", builder_params=bp),
    ])
    return apply_apex_rarity_to_plan(p, rarity)


def pickaxe(handle=0.9, span=0.6, rarity="common"):
    """Pickaxe with curved head."""
    bp = {"handle": handle, "span": span}
    p = _plan("pickaxe", "stylized arched mining pickaxe", 6000, ["wood", "iron"], [
        _part("pickaxe_handle", "procedural_mesh", "wood", (0, 0, 0), builder="pickaxe_handle", builder_params=bp),
        _part("pickaxe_head", "procedural_mesh", "iron", (0, 0, 0), builder="pickaxe_head", builder_params=bp),
    ])
    return apply_apex_rarity_to_plan(p, rarity)


def shovel(handle=1.0, rarity="common"):
    """D-grip spade shovel."""
    bp = {"handle": handle}
    p = _plan("shovel", "stylized D-handle spade shovel", 6000, ["wood", "iron"], [
        _part("shovel_handle", "procedural_mesh", "wood", (0, 0, 0), builder="shovel_handle", builder_params=bp),
        _part("shovel_blade", "procedural_mesh", "iron", (0, 0, 0), builder="shovel_blade", builder_params=bp),
    ])
    return apply_apex_rarity_to_plan(p, rarity)


def wrench(length=0.25, rarity="common"):
    """Combination wrench."""
    bp = {"length": length}
    p = _plan("wrench", "stylized forged combination wrench", 6000, ["steel", "iron"], [
        _part("wrench_body", "procedural_mesh", "steel", (0, 0, 0), builder="wrench_body", builder_params=bp),
        _part("wrench_grip", "procedural_mesh", "iron", (0, 0, 0), builder="wrench_grip", builder_params=bp),
    ])
    return apply_apex_rarity_to_plan(p, rarity)


def saw(length=0.5, rarity="common"):
    """Hand saw with toothed blade."""
    bp = {"length": length}
    p = _plan("saw", "stylized toothed hand saw", 6000, ["steel", "wood"], [
        _part("saw_blade", "procedural_mesh", "steel", (0, 0, 0), builder="saw_blade", builder_params=bp),
        _part("saw_handle", "procedural_mesh", "wood", (0, 0, 0), builder="saw_handle", builder_params=bp),
    ])
    return apply_apex_rarity_to_plan(p, rarity)


def torch(rarity="common"):
    """Wall torch with flame."""
    bp = {}
    p = _plan("torch", "stylized torch with wrapped head & flame", 6000, ["wood", "cloth_red", "flame"], [
        _part("torch_stick", "procedural_mesh", "wood", (0, 0, 0), builder="torch_stick", builder_params=bp),
        _part("torch_wrap", "procedural_mesh", "cloth_red", (0, 0, 0), builder="torch_wrap", builder_params=bp),
        _part("torch_flame", "procedural_mesh", "flame", (0, 0, 0), builder="torch_flame", builder_params=bp),
    ])
    return apply_apex_rarity_to_plan(p, rarity)


def lantern(rarity="common"):
    """Articulated hand lantern with swinging bail handle, hatch door & wick flare morph."""
    bp = {}
    parts = [
        _part("lantern_base", "procedural_mesh", "iron", (0, 0, 0), builder="lantern_base", builder_params=bp),
        _part("lantern_glass", "procedural_mesh", "glass_warm", (0, 0, 0), builder="lantern_glass", builder_params=bp),
        _part("lantern_cage", "procedural_mesh", "iron", (0, 0, 0), builder="lantern_cage", builder_params=bp),
        _part("lantern_cap", "procedural_mesh", "iron", (0, 0, 0), builder="lantern_cap", builder_params=bp),
        _part("lantern_door", "procedural_mesh", "iron", (0, 0, 0), builder="lantern_door", builder_params=bp),
        _part("lantern_handle", "procedural_mesh", "iron", (0, 0, 0), builder="lantern_handle", builder_params=bp),
    ]
    articulation = weapon_prop_builder.get_mechanical_articulation("lantern", bp)
    p = _plan("lantern", "stylized articulated hand lantern", 10000, ["iron", "glass_warm"], parts,
              rig={"type": "mechanical", "weight_all": True}, articulation=articulation)
    p["preview"] = {"views": ["front", "three_quarter", "side", "posed"], "res": 768, "engine": "CYCLES", "samples": 24}
    return apply_apex_rarity_to_plan(p, rarity)


def fishing_rod(length=2.2, rarity="common"):
    """Fishing rod with reel and flexing tip."""
    bp = {"length": length}
    parts = [
        _part("rod_shaft", "procedural_mesh", "wood", (0, 0, 0), builder="rod_shaft", builder_params=bp),
        _part("rod_grip", "procedural_mesh", "leather", (0, 0, 0), builder="rod_grip", builder_params=bp),
        _part("rod_reel", "procedural_mesh", "iron", (0, 0, 0), builder="rod_reel", builder_params=bp),
        _part("rod_guides", "procedural_mesh", "steel", (0, 0, 0), builder="rod_guides", builder_params=bp),
    ]
    articulation = weapon_prop_builder.get_mechanical_articulation("fishing_rod", bp)
    p = _plan("fishing_rod", "stylized articulated fishing rod with flexing tip", 8000, ["wood", "leather", "iron", "steel"], parts,
              rig={"type": "mechanical", "weight_all": True}, articulation=articulation)
    p["preview"] = {"views": ["front", "three_quarter", "side", "posed"], "res": 768, "engine": "CYCLES", "samples": 24}
    return apply_apex_rarity_to_plan(p, rarity)


PRESETS = {f.__name__: f for f in (human, ogre, goblin, quadruped, dragon, serpent, spider, axe, war_hammer, mace, spear, dagger, bow,
                                   crossbow, staff, flintlock_pistol, blaster, hammer, pickaxe, shovel, wrench, saw, torch, lantern, fishing_rod)}
