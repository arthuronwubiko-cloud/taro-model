"""Sketchfab-grade procedural hard-surface, tool, prop, nature & architecture builder.

Pure-Python mechanical articulation definitions (zero top-level ``bpy`` / ``bmesh``
imports) paired with lazy-imported ``bmesh`` generators invoked from
``blender_plan_build.make_part`` via ``shape="procedural_mesh"``.

Supports all 28 non-character presets (12 weapons/shields + 16 tools/props/nature/architecture):
  Weapons & Shields (12):
    sword, shield, axe, war_hammer, mace, spear, dagger, bow, crossbow, staff,
    flintlock_pistol, blaster
  Tools, Props, Nature & Architecture (16):
    hammer, pickaxe, shovel, wrench, saw, torch, lantern, fishing_rod,
    crate, barrel, chair, table, lamp_post, tree_lowpoly, rock, house_basic
"""

from __future__ import annotations

import math


# ---------------------------------------------------------------------------
# Pure-Python Mechanical Rig, Morph & NLA Clip Specs (Safe without Blender)
# ---------------------------------------------------------------------------

def _mbone(
    name,
    parent,
    head,
    tail,
    connect=False,
    deform=True,
    roll_up=(0.0, 0.0, 1.0),
    part_match=None,
    part_exclude=None,
):
    d = {
        "name": name,
        "parent": parent,
        "head": [float(head[0]), float(head[1]), float(head[2])],
        "tail": [float(tail[0]), float(tail[1]), float(tail[2])],
        "connect": bool(connect),
        "deform": bool(deform),
        "roll_up": [float(roll_up[0]), float(roll_up[1]), float(roll_up[2])],
    }
    if part_match:
        d["part_match"] = list(part_match)
    if part_exclude:
        d["part_exclude"] = list(part_exclude)
    return d


def get_weapon_socket_spec(asset_name, params=None):
    """Return pure-Python Grip_Socket / Tip_Socket / Muzzle_Socket / Nock_Socket specs."""
    p = dict(params or {})

    def _sock(loc, rot_deg=(0.0, 0.0, 0.0)):
        lx, ly, lz = float(loc[0]), float(loc[1]), float(loc[2])
        return {
            "location": [lx, ly, lz],
            "rotation_euler_deg": [float(rot_deg[0]), float(rot_deg[1]), float(rot_deg[2])],
            "godot_local_pos": [lx, lz, -ly],
        }

    if asset_name == "sword":
        hl = float(p.get("handle_len", 0.22))
        L = float(p.get("blade_len", 0.90))
        return {"Grip_Socket": _sock((0.0, 0.0, hl * 0.5)), "Tip_Socket": _sock((0.0, 0.0, hl + L))}
    if asset_name == "shield":
        return {"Grip_Socket": _sock((0.0, 0.045, 0.0), (0.0, 0.0, 0.0))}
    if asset_name == "axe":
        L = float(p.get("handle", 0.90))
        bl = float(p.get("blade", 0.22))
        return {"Grip_Socket": _sock((0.0, 0.0, L * 0.28)), "Tip_Socket": _sock((0.02 + bl, 0.0, L - 0.07))}
    if asset_name in ("war_hammer", "wh"):
        L = float(p.get("handle", 1.0))
        return {"Grip_Socket": _sock((0.0, 0.0, 0.22)), "Tip_Socket": _sock((0.155, 0.0, L + 0.01))}
    if asset_name == "mace":
        L = float(p.get("handle", 0.72))
        return {"Grip_Socket": _sock((0.0, 0.0, 0.16)), "Tip_Socket": _sock((0.0, 0.0, L + 0.225))}
    if asset_name == "spear":
        L = float(p.get("length", 2.0))
        return {"Grip_Socket": _sock((0.0, 0.0, 0.90)), "Tip_Socket": _sock((0.0, 0.0, L + 0.34))}
    if asset_name == "dagger":
        b = float(p.get("blade_len", 0.26))
        return {"Grip_Socket": _sock((0.0, 0.0, 0.055)), "Tip_Socket": _sock((0.0, 0.0, 0.11 + b))}
    if asset_name == "bow":
        draw = float(p.get("draw", 0.18))
        return {
            "Grip_Socket": _sock((0.0, -0.015, 0.0)),
            "Muzzle_Socket": _sock((0.0, -0.06, 0.02)),
            "Nock_Socket": _sock((0.0, draw, 0.0)),
        }
    if asset_name == "crossbow":
        return {
            "Grip_Socket": _sock((0.0, 0.08, -0.045)),
            "Muzzle_Socket": _sock((0.0, -0.36, 0.064)),
            "Nock_Socket": _sock((0.0, -0.055, 0.042)),
        }
    if asset_name == "staff":
        H = float(p.get("height", 1.80))
        return {
            "Grip_Socket": _sock((0.0, 0.0, 0.0)),
            "Tip_Socket": _sock((0.0, 0.0, H - 0.60)),
            "Muzzle_Socket": _sock((0.0, 0.0, H - 0.60)),
        }
    if asset_name in ("flintlock_pistol", "pistol"):
        return {"Grip_Socket": _sock((0.0, 0.11, -0.02)), "Muzzle_Socket": _sock((0.0, -0.29, 0.088))}
    if asset_name == "blaster":
        return {"Grip_Socket": _sock((0.0, 0.075, -0.035)), "Muzzle_Socket": _sock((0.0, -0.36, 0.072))}
    if asset_name == "hammer":
        L = float(p.get("handle", 0.36))
        return {"Grip_Socket": _sock((0.0, 0.0, 0.10)), "Tip_Socket": _sock((0.09, 0.0, L + 0.02))}
    if asset_name == "pickaxe":
        L = float(p.get("handle", 0.90))
        span = float(p.get("span", 0.62))
        return {"Grip_Socket": _sock((0.0, 0.0, L * 0.30)), "Tip_Socket": _sock((span * 0.5, 0.0, L - 0.035))}
    if asset_name == "shovel":
        L = float(p.get("handle", 1.0))
        return {"Grip_Socket": _sock((0.0, 0.0, L * 0.65)), "Tip_Socket": _sock((0.0, 0.0, 0.0))}
    if asset_name == "wrench":
        L = float(p.get("length", 0.26))
        return {"Grip_Socket": _sock((0.0, 0.0, L * 0.45)), "Tip_Socket": _sock((0.0, 0.0, L + 0.03))}
    if asset_name == "saw":
        L = float(p.get("length", 0.52))
        return {"Grip_Socket": _sock((-0.065, 0.0, 0.058)), "Tip_Socket": _sock((L, 0.0, 0.02))}
    if asset_name == "torch":
        return {"Grip_Socket": _sock((0.0, 0.0, 0.16)), "Tip_Socket": _sock((0.0, 0.0, 0.82))}
    if asset_name == "lantern":
        return {"Grip_Socket": _sock((0.0, 0.0, 0.315)), "Tip_Socket": _sock((0.0, 0.0, 0.105))}
    if asset_name in ("fishing_rod", "rod"):
        L = float(p.get("length", 2.2))
        return {"Grip_Socket": _sock((0.0, 0.0, 0.15)), "Tip_Socket": _sock((0.140 * L, 0.0, L))}
    return {"Grip_Socket": _sock((0.0, 0.0, 0.0))}


def get_mechanical_articulation(asset_name, params=None):
    """Return pure-Python articulation spec for the 8 rigged hard-surface/arch assets."""
    p = dict(params or {})
    up = (0.0, 0.0, 1.0)
    fwd = (0.0, -1.0, 0.0)

    if asset_name == "bow":
        H = float(p.get("height", 1.5))
        draw = float(p.get("draw", 0.18))
        tip_y = draw * 1.02
        bones = [
            _mbone("root", None, (0, 0, -0.05), (0, 0, 0.05), deform=False, roll_up=fwd),
            _mbone("riser", "root", (0, 0, -0.14 * H), (0, 0, 0.14 * H), roll_up=fwd),
            _mbone("limb_upper_01", "riser", (0, 0.02 * draw, 0.14 * H), (0, 0.42 * tip_y, 0.34 * H), connect=True, roll_up=fwd),
            _mbone("limb_upper_02", "limb_upper_01", (0, 0.42 * tip_y, 0.34 * H), (0, tip_y, 0.50 * H), connect=True, roll_up=fwd),
            _mbone("limb_lower_01", "riser", (0, 0.02 * draw, -0.14 * H), (0, 0.42 * tip_y, -0.34 * H), roll_up=fwd),
            _mbone("limb_lower_02", "limb_lower_01", (0, 0.42 * tip_y, -0.34 * H), (0, tip_y, -0.50 * H), connect=True, roll_up=fwd),
            _mbone("string_nock", "riser", (0, tip_y, 0.0), (0, tip_y + 0.08, 0.0), roll_up=up),
        ]
        morphs = [
            {"name": "draw_string", "meshes": ["bow_limb_upper", "bow_limb_lower", "bow_string"], "zones": [
                {"center": [0.0, tip_y, 0.48 * H], "radius": 0.24 * H, "delta": [0.0, 0.08, -0.028 * H]},
                {"center": [0.0, tip_y, -0.48 * H], "radius": 0.24 * H, "delta": [0.0, 0.08, 0.028 * H]},
            ]},
        ]
        clips = {
            "idle": {"frames": 31, "keyframes": {
                1: {"riser": {"axis_angles": [[0, 0, 1, 0.0]]}},
                16: {"limb_upper_01": {"axis_angles": [[1, 0, 0, 0.015]]}, "limb_lower_01": {"axis_angles": [[-1, 0, 0, 0.015]]}},
                31: {"riser": {"axis_angles": [[0, 0, 1, 0.0]]}},
            }},
            "draw_hold": {"frames": 31, "keyframes": {
                1: {"limb_upper_01": {"axis_angles": [[1, 0, 0, 0.0]]}},
                20: {"riser": {"axis_angles": [[0, 1, 0, -0.18]]},
                     "limb_upper_01": {"axis_angles": [[-1, 0, 0, 0.22]]}, "limb_upper_02": {"axis_angles": [[-1, 0, 0, 0.28]]},
                     "limb_lower_01": {"axis_angles": [[1, 0, 0, 0.22]]}, "limb_lower_02": {"axis_angles": [[1, 0, 0, 0.28]]},
                     "string_nock": {"loc": [0.0, 0.34, 0.0]}},
                31: {"riser": {"axis_angles": [[0, 1, 0, -0.18]]},
                     "limb_upper_01": {"axis_angles": [[-1, 0, 0, 0.22]]}, "limb_upper_02": {"axis_angles": [[-1, 0, 0, 0.28]]},
                     "limb_lower_01": {"axis_angles": [[1, 0, 0, 0.22]]}, "limb_lower_02": {"axis_angles": [[1, 0, 0, 0.28]]},
                     "string_nock": {"loc": [0.0, 0.34, 0.0]}},
            }, "shape_keys": {"draw_string": {1: 0.0, 20: 1.0, 31: 1.0}}},
            "release_twang": {"frames": 21, "keyframes": {
                1: {"limb_upper_01": {"axis_angles": [[-1, 0, 0, 0.22]]}, "limb_upper_02": {"axis_angles": [[-1, 0, 0, 0.28]]},
                    "limb_lower_01": {"axis_angles": [[1, 0, 0, 0.22]]}, "limb_lower_02": {"axis_angles": [[1, 0, 0, 0.28]]},
                    "string_nock": {"loc": [0.0, 0.34, 0.0]}},
                5: {"limb_upper_01": {"axis_angles": [[1, 0, 0, 0.08]]}, "limb_upper_02": {"axis_angles": [[1, 0, 0, 0.11]]},
                    "limb_lower_01": {"axis_angles": [[-1, 0, 0, 0.08]]}, "limb_lower_02": {"axis_angles": [[-1, 0, 0, 0.11]]},
                    "string_nock": {"loc": [0.0, -0.055, 0.0]}},
                10: {"limb_upper_01": {"axis_angles": [[-1, 0, 0, 0.06]]}, "limb_upper_02": {"axis_angles": [[-1, 0, 0, 0.08]]},
                     "limb_lower_01": {"axis_angles": [[1, 0, 0, 0.06]]}, "limb_lower_02": {"axis_angles": [[1, 0, 0, 0.08]]},
                     "string_nock": {"loc": [0.0, 0.04, 0.0]}},
                15: {"limb_upper_01": {"axis_angles": [[1, 0, 0, 0.02]]}, "limb_upper_02": {"axis_angles": [[1, 0, 0, 0.03]]},
                     "limb_lower_01": {"axis_angles": [[-1, 0, 0, 0.02]]}, "limb_lower_02": {"axis_angles": [[-1, 0, 0, 0.03]]},
                     "string_nock": {"loc": [0.0, -0.015, 0.0]}},
                21: {"limb_upper_01": {"axis_angles": [[1, 0, 0, 0.0]]}, "limb_upper_02": {"axis_angles": [[1, 0, 0, 0.0]]},
                     "limb_lower_01": {"axis_angles": [[1, 0, 0, 0.0]]}, "limb_lower_02": {"axis_angles": [[1, 0, 0, 0.0]]},
                     "string_nock": {"loc": [0.0, 0.0, 0.0]}},
            }, "shape_keys": {"draw_string": {1: 1.0, 5: 0.0, 10: 0.22, 15: 0.0, 21: 0.0}}},
        }
        return {
            "bones": bones,
            "morphs": morphs,
            "clips": clips,
            "sockets": get_weapon_socket_spec("bow", p),
            "projectile_part": "bow_arrow",
            "flex_aliases": {
                "bow_limb_upper": ["Limb_Upper", "Limb_Top", "Limb_-1", "Limb_-1.0"],
                "bow_limb_lower": ["Limb_Lower", "Limb_Bot", "Limb_1", "Limb_1.0"],
                "bow_string": ["Bowstring", "string_nock"],
                "bow_riser": ["Riser_Grip", "bow_handle_grip"],
                "bow_arrow": ["Loaded_Arrow"],
            },
            "rigid_map": {"bow_riser": "riser", "bow_handle_grip": "riser", "bow_arrow": "string_nock"},
            "flex_map": {
                "bow_limb_upper": {"bones": ["riser", "limb_upper_01", "limb_upper_02"], "origin": [0, 0, 0.10 * H], "axis": [0, 0, 1], "span": 0.40 * H},
                "bow_limb_lower": {"bones": ["riser", "limb_lower_01", "limb_lower_02"], "origin": [0, 0, -0.10 * H], "axis": [0, 0, -1], "span": 0.40 * H},
                "bow_string": {"bones": ["limb_lower_02", "string_nock", "limb_upper_02"], "origin": [0, 0, -0.50 * H], "axis": [0, 0, 1], "span": H},
            },
        }

    if asset_name == "crossbow":
        W = float(p.get("width", 0.64))
        bones = [
            _mbone("root", None, (0, 0, -0.04), (0, 0, 0.04), deform=False, roll_up=up),
            _mbone("stock", "root", (0, 0.25, 0.02), (0, -0.32, 0.02), roll_up=up),
            _mbone("prod_L", "stock", (0.04, -0.24, 0.03), (W * 0.50, -0.10, 0.03), roll_up=up),
            _mbone("prod_R", "stock", (-0.04, -0.24, 0.03), (-W * 0.50, -0.10, 0.03), roll_up=up),
            _mbone("string_carriage", "stock", (0, -0.06, 0.045), (0, 0.04, 0.045), roll_up=up),
            _mbone("trigger", "stock", (0, 0.09, -0.015), (0, 0.11, -0.055), roll_up=fwd),
            _mbone("stirrup", "stock", (0, -0.34, 0.01), (0, -0.44, -0.04), roll_up=up),
        ]
        morphs = [
            {"name": "string_cocked", "meshes": ["crossbow_prod_L", "crossbow_prod_R", "crossbow_string"], "zones": [
                {"center": [W * 0.48, -0.06, 0.035], "radius": 0.24 * W, "delta": [0.0, 0.03, 0.0]},
                {"center": [-W * 0.48, -0.06, 0.035], "radius": 0.24 * W, "delta": [0.0, 0.03, 0.0]},
            ]},
        ]
        clips = {
            "idle": {"frames": 31, "keyframes": {
                1: {"stock": {"axis_angles": [[0, 0, 1, 0.0]]}},
                16: {"trigger": {"axis_angles": [[1, 0, 0, 0.04]]}},
                31: {"stock": {"axis_angles": [[0, 0, 1, 0.0]]}},
            }},
            "cock_load": {"frames": 31, "keyframes": {
                1: {"string_carriage": {"loc": [0, 0, 0]}},
                20: {"prod_L": {"axis_angles": [[0, 0, 1, 0.20]]}, "prod_R": {"axis_angles": [[0, 0, -1, 0.20]]},
                     "string_carriage": {"loc": [0, 0.17, 0]}, "stirrup": {"axis_angles": [[1, 0, 0, -0.10]]}},
                31: {"prod_L": {"axis_angles": [[0, 0, 1, 0.20]]}, "prod_R": {"axis_angles": [[0, 0, -1, 0.20]]},
                     "string_carriage": {"loc": [0, 0.17, 0]}},
            }, "shape_keys": {"string_cocked": {1: 0.0, 20: 1.0, 31: 1.0}}},
            "fire_release": {"frames": 21, "keyframes": {
                1: {"prod_L": {"axis_angles": [[0, 0, 1, 0.20]]}, "prod_R": {"axis_angles": [[0, 0, -1, 0.20]]},
                    "string_carriage": {"loc": [0, 0.17, 0]}, "trigger": {"axis_angles": [[1, 0, 0, 0.0]]}},
                6: {"trigger": {"axis_angles": [[1, 0, 0, -0.26]]},
                    "prod_L": {"axis_angles": [[0, 0, -1, 0.07]]}, "prod_R": {"axis_angles": [[0, 0, 1, 0.07]]},
                    "string_carriage": {"loc": [0, -0.025, 0]}},
                21: {"trigger": {"axis_angles": [[1, 0, 0, 0.0]]},
                     "prod_L": {"axis_angles": [[0, 0, 1, 0.0]]}, "prod_R": {"axis_angles": [[0, 0, -1, 0.0]]},
                     "string_carriage": {"loc": [0, 0.0, 0]}},
            }, "shape_keys": {"string_cocked": {1: 1.0, 6: 0.0, 21: 0.0}}},
        }
        return {
            "bones": bones,
            "morphs": morphs,
            "clips": clips,
            "sockets": get_weapon_socket_spec("crossbow", p),
            "projectile_part": "crossbow_bolt",
            "flex_aliases": {
                "crossbow_prod_L": ["Steel_Prod", "prod_L"],
                "crossbow_prod_R": ["Steel_Prod", "prod_R"],
                "crossbow_string": ["Bowstring", "string_carriage"],
                "crossbow_bolt": ["Loaded_Bolt", "Bolt_Broadhead"],
                "crossbow_stock": ["Tiller_Stock", "Pistol_Grip"],
            },
            "rigid_map": {
                "crossbow_stock": "stock",
                "crossbow_bolt_rail": "stock",
                "crossbow_prod_L": "prod_L",
                "crossbow_prod_R": "prod_R",
                "crossbow_trigger": "trigger",
                "crossbow_stirrup": "stirrup",
                "crossbow_bolt": "string_carriage",
            },
            "flex_map": {
                "crossbow_string": {"bones": ["prod_R", "string_carriage", "prod_L"], "origin": [-0.50 * W, 0, 0], "axis": [1, 0, 0], "span": W},
            },
        }

    if asset_name == "staff":
        H = float(p.get("height", 1.8))
        bones = [
            _mbone("root", None, (0, 0, -0.04), (0, 0, 0.04), deform=False, roll_up=fwd),
            _mbone("shaft", "root", (0, 0, -0.82), (0, 0, H - 0.85), roll_up=fwd),
            _mbone("crown", "shaft", (0, 0, H - 0.90), (0, 0, H - 0.66), connect=True, roll_up=fwd),
            _mbone("orb_core", "crown", (0, 0, H - 0.72), (0, 0, H - 0.60), roll_up=fwd),
            _mbone("rune_ring_inner", "crown", (0, 0, H - 0.72), (0.09, 0, H - 0.72), roll_up=up),
            _mbone("rune_ring_outer", "crown", (0, 0, H - 0.72), (-0.12, 0, H - 0.72), roll_up=up),
        ]
        morphs = [
            {"name": "orb_pulse", "meshes": ["staff_orb"], "zones": [
                {"center": [0.0, 0.0, H - 0.66], "radius": 0.14, "scale": [1.18, 1.18, 1.18]},
            ]},
        ]
        clips = {
            "idle_hover": {"frames": 49, "keyframes": {
                1: {"orb_core": {"loc": [0, 0, 0]}, "rune_ring_inner": {"axis_angles": [[0, 0, 1, 0.0]]}},
                25: {"orb_core": {"loc": [0, 0, 0.018]}, "rune_ring_inner": {"axis_angles": [[0, 0, 1, 1.57]]}, "rune_ring_outer": {"axis_angles": [[0, 0, -1, 0.78]]}},
                49: {"orb_core": {"loc": [0, 0, 0]}, "rune_ring_inner": {"axis_angles": [[0, 0, 1, 3.14]]}},
            }, "shape_keys": {"orb_pulse": {1: 0.0, 25: 0.85, 49: 0.0}}},
            "cast_spin": {"frames": 31, "keyframes": {
                1: {"rune_ring_inner": {"axis_angles": [[0, 0, 1, 0.0]]}},
                20: {"shaft": {"axis_angles": [[0, 1, 0, 0.22], [1, 0, 0, -0.12]]},
                     "orb_core": {"loc": [0, 0, 0.055]},
                     "rune_ring_inner": {"axis_angles": [[1, 0, 0, 0.85], [0, 0, 1, 1.1]]},
                     "rune_ring_outer": {"axis_angles": [[0, 1, 0, -0.78], [0, 0, -1, 0.9]]}},
                31: {"shaft": {"axis_angles": [[0, 1, 0, 0.22], [1, 0, 0, -0.12]]},
                     "orb_core": {"loc": [0, 0, 0.055]},
                     "rune_ring_inner": {"axis_angles": [[1, 0, 0, 0.85], [0, 0, 1, 1.1]]},
                     "rune_ring_outer": {"axis_angles": [[0, 1, 0, -0.78], [0, 0, -1, 0.9]]}},
            }, "shape_keys": {"orb_pulse": {1: 0.0, 20: 1.0, 31: 1.0}}},
        }
        return {
            "bones": bones,
            "morphs": morphs,
            "clips": clips,
            "rigid_map": {
                "staff_shaft": "shaft",
                "staff_wrap": "shaft",
                "staff_crown": "crown",
                "staff_orb": "orb_core",
                "staff_ring_inner": "rune_ring_inner",
                "staff_ring_outer": "rune_ring_outer",
            },
        }

    if asset_name == "flintlock_pistol":
        bones = [
            _mbone("root", None, (0, 0, -0.04), (0, 0, 0.04), deform=False, roll_up=up),
            _mbone("frame", "root", (0, 0.06, 0.02), (0, -0.26, 0.08), roll_up=up),
            _mbone("cock_hammer", "frame", (0.02, 0.02, 0.08), (0.02, 0.04, 0.145), roll_up=fwd),
            _mbone("frizzen", "frame", (0.02, -0.03, 0.095), (0.02, -0.03, 0.145), roll_up=fwd),
            _mbone("trigger", "frame", (0.0, 0.025, 0.025), (0.0, 0.035, -0.015), roll_up=fwd),
            _mbone("ramrod", "frame", (0, -0.05, 0.052), (0, -0.25, 0.052), roll_up=up),
        ]
        morphs = [
            {"name": "muzzle_kick", "meshes": ["pistol_barrel"], "zones": [
                {"center": [0.0, -0.28, 0.092], "radius": 0.05, "scale": [1.08, 1.04, 1.08]},
            ]},
        ]
        clips = {
            "idle": {"frames": 31, "keyframes": {
                1: {"cock_hammer": {"axis_angles": [[1, 0, 0, 0.0]]}},
                16: {"cock_hammer": {"axis_angles": [[1, 0, 0, -0.04]]}},
                31: {"cock_hammer": {"axis_angles": [[1, 0, 0, 0.0]]}},
            }},
            "cock_aim": {"frames": 31, "keyframes": {
                1: {"cock_hammer": {"axis_angles": [[1, 0, 0, 0.0]]}},
                20: {"cock_hammer": {"axis_angles": [[-1, 0, 0, 0.62]]}, "frizzen": {"axis_angles": [[1, 0, 0, 0.18]]},
                     "trigger": {"axis_angles": [[1, 0, 0, -0.18]]}},
                31: {"cock_hammer": {"axis_angles": [[-1, 0, 0, 0.62]]}, "frizzen": {"axis_angles": [[1, 0, 0, 0.18]]}},
            }},
            "fire_snap": {"frames": 21, "keyframes": {
                1: {"cock_hammer": {"axis_angles": [[-1, 0, 0, 0.62]]}},
                7: {"cock_hammer": {"axis_angles": [[1, 0, 0, 0.42]]}, "frizzen": {"axis_angles": [[1, 0, 0, 0.72]]},
                    "frame": {"axis_angles": [[1, 0, 0, 0.16]]}},
                21: {"cock_hammer": {"axis_angles": [[1, 0, 0, 0.0]]}, "frame": {"axis_angles": [[1, 0, 0, 0.0]]}},
            }, "shape_keys": {"muzzle_kick": {1: 0.0, 7: 1.0, 21: 0.0}}},
        }
        return {
            "bones": bones,
            "morphs": morphs,
            "clips": clips,
            "rigid_map": {
                "pistol_stock": "frame",
                "pistol_barrel": "frame",
                "pistol_lockplate": "frame",
                "pistol_hammer": "cock_hammer",
                "pistol_frizzen": "frizzen",
                "pistol_trigger": "trigger",
                "pistol_ramrod": "ramrod",
            },
        }

    if asset_name == "blaster":
        bones = [
            _mbone("root", None, (0, 0, -0.04), (0, 0, 0.04), deform=False, roll_up=up),
            _mbone("receiver", "root", (0, 0.08, 0.06), (0, -0.28, 0.06), roll_up=up),
            _mbone("bolt_slide", "receiver", (0, 0.02, 0.105), (0, -0.14, 0.105), roll_up=up),
            _mbone("cooling_vents", "receiver", (0, -0.12, 0.08), (0, -0.26, 0.08), roll_up=up),
            _mbone("plasma_core", "receiver", (0, -0.02, 0.12), (0, -0.10, 0.12), roll_up=up),
            _mbone("trigger", "receiver", (0, 0.04, 0.01), (0, 0.05, -0.03), roll_up=fwd),
        ]
        morphs = [
            {"name": "core_surge", "meshes": ["blaster_cell"], "zones": [
                {"center": [0.0, -0.05, 0.115], "radius": 0.12, "scale": [1.14, 1.04, 1.14]},
            ]},
        ]
        clips = {
            "idle_glow": {"frames": 49, "keyframes": {
                1: {"plasma_core": {"loc": [0, 0, 0]}},
                25: {"plasma_core": {"loc": [0, 0, 0.006]}},
                49: {"plasma_core": {"loc": [0, 0, 0]}},
            }, "shape_keys": {"core_surge": {1: 0.0, 25: 0.65, 49: 0.0}}},
            "charge_open": {"frames": 31, "keyframes": {
                1: {"bolt_slide": {"loc": [0, 0, 0]}},
                20: {"bolt_slide": {"loc": [0, 0.045, 0]}, "cooling_vents": {"loc": [0, 0, 0.014]},
                     "plasma_core": {"loc": [0, 0, 0.018]}, "trigger": {"axis_angles": [[1, 0, 0, -0.24]]}},
                31: {"bolt_slide": {"loc": [0, 0.045, 0]}, "cooling_vents": {"loc": [0, 0, 0.014]},
                     "plasma_core": {"loc": [0, 0, 0.018]}},
            }, "shape_keys": {"core_surge": {1: 0.0, 20: 1.0, 31: 1.0}}},
        }
        return {
            "bones": bones,
            "morphs": morphs,
            "clips": clips,
            "rigid_map": {
                "blaster_body": "receiver",
                "blaster_grip": "receiver",
                "blaster_barrel": "receiver",
                "blaster_slide": "bolt_slide",
                "blaster_vents": "cooling_vents",
                "blaster_cell": "plasma_core",
                "blaster_trigger": "trigger",
            },
        }

    if asset_name == "lantern":
        bones = [
            _mbone("root", None, (0, 0, 0.31), (0, 0, 0.25), deform=False, roll_up=fwd),
            _mbone("bail_handle", "root", (0, 0, 0.24), (0, 0, 0.33), roll_up=fwd),
            _mbone("lantern_body", "bail_handle", (0, 0, 0.24), (0, 0, 0.01), roll_up=fwd),
            _mbone("glass_core", "lantern_body", (0, 0, 0.04), (0, 0, 0.18), roll_up=fwd),
            _mbone("hatch_door", "lantern_body", (0.055, -0.025, 0.11), (0.055, -0.025, 0.18), roll_up=fwd),
        ]
        morphs = [
            {"name": "wick_flare", "meshes": ["lantern_glass"], "zones": [
                {"center": [0.0, 0.0, 0.10], "radius": 0.08, "scale": [1.08, 1.08, 1.12]},
            ]},
        ]
        clips = {
            "idle_hang": {"frames": 49, "keyframes": {
                1: {"lantern_body": {"axis_angles": [[1, 0, 0, 0.04]]}},
                25: {"lantern_body": {"axis_angles": [[-1, 0, 0, 0.04]]}},
                49: {"lantern_body": {"axis_angles": [[1, 0, 0, 0.04]]}},
            }, "shape_keys": {"wick_flare": {1: 0.0, 25: 0.75, 49: 0.0}}},
            "swing_stride": {"frames": 31, "keyframes": {
                1: {"lantern_body": {"axis_angles": [[1, 0, 0, 0.0]]}},
                18: {"lantern_body": {"axis_angles": [[1, 0, 0, 0.28], [0, 1, 0, 0.14]]},
                     "hatch_door": {"axis_angles": [[0, 0, 1, -0.55]]}},
                31: {"lantern_body": {"axis_angles": [[1, 0, 0, 0.28], [0, 1, 0, 0.14]]}},
            }, "shape_keys": {"wick_flare": {1: 0.0, 18: 1.0, 31: 1.0}}},
        }
        return {
            "bones": bones,
            "morphs": morphs,
            "clips": clips,
            "rigid_map": {
                "lantern_handle": "bail_handle",
                "lantern_base": "lantern_body",
                "lantern_cage": "lantern_body",
                "lantern_cap": "lantern_body",
                "lantern_glass": "glass_core",
                "lantern_door": "hatch_door",
            },
        }

    if asset_name == "fishing_rod":
        L = float(p.get("length", 2.2))
        bones = [
            _mbone("root", None, (0, 0, -0.04), (0, 0, 0.04), deform=False, roll_up=fwd),
            _mbone("butt_handle", "root", (0, 0, 0.0), (0, 0, 0.22 * L), roll_up=fwd),
            _mbone("rod_01", "butt_handle", (0, 0, 0.22 * L), (0.015 * L, 0, 0.48 * L), connect=True, roll_up=fwd),
            _mbone("rod_02", "rod_01", (0.015 * L, 0, 0.48 * L), (0.040 * L, 0, 0.74 * L), connect=True, roll_up=fwd),
            _mbone("rod_03", "rod_02", (0.040 * L, 0, 0.74 * L), (0.085 * L, 0, 0.90 * L), connect=True, roll_up=fwd),
            _mbone("rod_tip", "rod_03", (0.085 * L, 0, 0.90 * L), (0.140 * L, 0, L), connect=True, roll_up=fwd),
            _mbone("reel_spool", "butt_handle", (0, -0.045, 0.26), (0.02, -0.045, 0.26), roll_up=up),
            _mbone("bail_arm", "reel_spool", (0, -0.068, 0.26), (0, -0.068, 0.30), roll_up=fwd),
        ]
        morphs = [
            {"name": "line_taut", "meshes": ["rod_shaft", "rod_guides"], "zones": [
                {"center": [0.140 * L, 0.0, L], "radius": 0.45 * L, "delta": [0.06 * L, -0.08 * L, -0.10 * L]},
            ]},
        ]
        clips = {
            "idle_hold": {"frames": 49, "keyframes": {
                1: {"rod_02": {"axis_angles": [[0, 1, 0, 0.0]]}},
                25: {"rod_02": {"axis_angles": [[0, 1, 0, 0.05]]}, "rod_03": {"axis_angles": [[0, 1, 0, 0.08]]}, "rod_tip": {"axis_angles": [[0, 1, 0, 0.12]]}},
                49: {"rod_02": {"axis_angles": [[0, 1, 0, 0.0]]}},
            }},
            "reel_fight": {"frames": 31, "keyframes": {
                1: {"rod_01": {"axis_angles": [[0, 1, 0, 0.0]]}},
                20: {"rod_01": {"axis_angles": [[0, 1, 0, 0.14]]}, "rod_02": {"axis_angles": [[0, 1, 0, 0.26]]},
                     "rod_03": {"axis_angles": [[0, 1, 0, 0.34]]}, "rod_tip": {"axis_angles": [[0, 1, 0, 0.42]]},
                     "reel_spool": {"axis_angles": [[1, 0, 0, 2.2]]}},
                31: {"rod_01": {"axis_angles": [[0, 1, 0, 0.14]]}, "rod_02": {"axis_angles": [[0, 1, 0, 0.26]]},
                     "rod_03": {"axis_angles": [[0, 1, 0, 0.34]]}, "rod_tip": {"axis_angles": [[0, 1, 0, 0.42]]}},
            }, "shape_keys": {"line_taut": {1: 0.0, 20: 1.0, 31: 1.0}}},
        }
        return {
            "bones": bones,
            "morphs": morphs,
            "clips": clips,
            "rigid_map": {"rod_grip": "butt_handle", "rod_reel": "reel_spool"},
            "flex_map": {
                "rod_shaft": {"bones": ["butt_handle", "rod_01", "rod_02", "rod_03", "rod_tip"], "origin": [0, 0, 0], "axis": [0, 0, 1], "span": L},
                "rod_guides": {"bones": ["butt_handle", "rod_01", "rod_02", "rod_03", "rod_tip"], "origin": [0, 0, 0], "axis": [0, 0, 1], "span": L},
            },
        }

    if asset_name == "house_basic":
        w = float(p.get("width", 4.0))
        d = float(p.get("depth", 3.0))
        wh = float(p.get("wall_h", 2.5))
        bones = [
            _mbone("root", None, (0, 0, 0), (0, 0, 0.6), deform=False, roll_up=up),
            _mbone("structure", "root", (0, 0, 0), (0, 0, wh), roll_up=fwd),
            _mbone("door_leaf", "structure", (-0.42, -d * 0.5 - 0.02, 0.12), (-0.42, -d * 0.5 - 0.02, 1.98), roll_up=fwd),
            _mbone("door_latch", "door_leaf", (0.34, -d * 0.5 - 0.06, 0.96), (0.34, -d * 0.5 - 0.12, 0.96), roll_up=up),
            _mbone("shutter_L", "structure", (w * 0.30 + 0.38, -d * 0.5 - 0.03, 1.48), (w * 0.30 + 0.38, -d * 0.5 - 0.03, 2.08), roll_up=fwd),
            _mbone("shutter_R", "structure", (-w * 0.30 - 0.38, -d * 0.5 - 0.03, 1.48), (-w * 0.30 - 0.38, -d * 0.5 - 0.03, 2.08), roll_up=fwd),
        ]
        morphs = [
            {"name": "lantern_warm", "meshes": ["house_windows"], "zones": [
                {"center": [-w * 0.30, -d * 0.5, 1.5], "radius": 0.55, "scale": [1.03, 1.03, 1.03]},
                {"center": [w * 0.30, -d * 0.5, 1.5], "radius": 0.55, "scale": [1.03, 1.03, 1.03]},
            ]},
        ]
        clips = {
            "idle": {"frames": 31, "keyframes": {
                1: {"door_leaf": {"axis_angles": [[0, 0, 1, 0.0]]}},
                16: {"shutter_L": {"axis_angles": [[0, 0, 1, 0.04]]}, "shutter_R": {"axis_angles": [[0, 0, -1, 0.04]]}},
                31: {"door_leaf": {"axis_angles": [[0, 0, 1, 0.0]]}},
            }},
            "door_open": {"frames": 31, "keyframes": {
                1: {"door_leaf": {"axis_angles": [[0, 0, 1, 0.0]]}},
                20: {"door_leaf": {"axis_angles": [[0, 0, -1, 1.05]]}, "door_latch": {"axis_angles": [[0, 1, 0, -0.35]]},
                     "shutter_L": {"axis_angles": [[0, 0, 1, 0.25]]}, "shutter_R": {"axis_angles": [[0, 0, -1, 0.25]]}},
                31: {"door_leaf": {"axis_angles": [[0, 0, -1, 1.05]]}, "shutter_L": {"axis_angles": [[0, 0, 1, 0.25]]}},
            }, "shape_keys": {"lantern_warm": {1: 0.0, 20: 1.0, 31: 1.0}}},
        }
        return {
            "bones": bones,
            "morphs": morphs,
            "clips": clips,
            "rigid_map": {
                "house_walls": "structure",
                "house_timber": "structure",
                "house_roof": "structure",
                "house_stone": "structure",
                "house_windows": "structure",
                "house_door": "door_leaf",
                "house_shutters_L": "shutter_L",
                "house_shutters_R": "shutter_R",
            },
        }

    raise ValueError(f"Unknown articulated mechanical preset: {asset_name!r}")


# ---------------------------------------------------------------------------
# Lazy BMesh Helpers (Imported Inside Blender Build Only)
# ---------------------------------------------------------------------------

def _bm_tools():
    import bmesh
    from mathutils import Euler, Matrix, Vector
    return bmesh, Euler, Matrix, Vector


def _ortho_basis(tangent, up_hint=(0.0, 0.0, 1.0)):
    _, _, _, Vector = _bm_tools()
    t = Vector(tangent)
    if t.length < 1e-8:
        t = Vector((0.0, 0.0, 1.0))
    t.normalize()
    up = Vector(up_hint)
    if abs(t.dot(up.normalized())) > 0.96:
        up = Vector((0.0, -1.0, 0.0)) if abs(t.y) < 0.9 else Vector((1.0, 0.0, 0.0))
    u = up.cross(t).normalized()
    v = t.cross(u).normalized()
    return t, u, v


def _add_loft_profiles(bm, rings, cap_start=True, cap_end=True, closed_loop=False):
    """Loft closed rings of 3D coordinates cleanly with zero N-gons or closed-loop torus stitching."""
    bmesh, _, _, Vector = _bm_tools()
    if len(rings) < 2:
        return
    b_rings = [[bm.verts.new(Vector(p)) for p in ring] for ring in rings]
    n_seg = len(b_rings[0])
    for r_i in range(len(b_rings) - 1):
        ra, rb = b_rings[r_i], b_rings[r_i + 1]
        for s_i in range(n_seg):
            sn = (s_i + 1) % n_seg
            try:
                bm.faces.new((ra[s_i], ra[sn], rb[sn], rb[s_i]))
            except ValueError:
                pass
    if closed_loop:
        ra, rb = b_rings[-1], b_rings[0]
        for s_i in range(n_seg):
            sn = (s_i + 1) % n_seg
            try:
                bm.faces.new((ra[s_i], ra[sn], rb[sn], rb[s_i]))
            except ValueError:
                pass
        return
    if cap_start:
        if n_seg > 4:
            vc = bm.verts.new(sum((v.co for v in b_rings[0]), Vector()) / n_seg)
            for s_i in range(n_seg):
                sn = (s_i + 1) % n_seg
                try:
                    bm.faces.new((vc, b_rings[0][sn], b_rings[0][s_i]))
                except ValueError:
                    pass
        else:
            try:
                bm.faces.new(list(reversed(b_rings[0])))
            except ValueError:
                pass
    if cap_end:
        if n_seg > 4:
            vc = bm.verts.new(sum((v.co for v in b_rings[-1]), Vector()) / n_seg)
            for s_i in range(n_seg):
                sn = (s_i + 1) % n_seg
                try:
                    bm.faces.new((vc, b_rings[-1][s_i], b_rings[-1][sn]))
                except ValueError:
                    pass
        else:
            try:
                bm.faces.new(b_rings[-1])
            except ValueError:
                pass


def _ring_circle(pos, tang, rx, ry=None, seg=12, up=(0.0, 0.0, 1.0)):
    if ry is None:
        ry = rx
    _, _, _, Vector = _bm_tools()
    c = Vector(pos)
    _, u, v = _ortho_basis(tang, up)
    pts = []
    for i in range(seg):
        a = 2.0 * math.pi * i / seg
        pts.append(c + u * (math.cos(a) * rx) + v * (math.sin(a) * ry))
    return pts


def _ring_chamfer_rect(pos, tang, rx, ry, chamfer=0.22, up=(0.0, 0.0, 1.0)):
    """Return an 8-point chamfered rectangle profile around tangent."""
    _, _, _, Vector = _bm_tools()
    c = Vector(pos)
    _, u, v = _ortho_basis(tang, up)
    cx = rx * max(0.05, min(0.45, chamfer))
    cy = ry * max(0.05, min(0.45, chamfer))
    raw = [
        (rx, ry - cy), (rx - cx, ry),
        (-rx + cx, ry), (-rx, ry - cy),
        (-rx, -ry + cy), (-rx + cx, -ry),
        (rx - cx, -ry), (rx, -ry + cy),
    ]
    return [c + u * pu + v * pv for pu, pv in raw]


def _ring_blade_diamond(pos, tang, half_w, half_thick, fuller_w=0.24, up=(0.0, -1.0, 0.0)):
    """8-vertex crisp diamond/fuller sword/axe cross-section (edges on +-X, faces toward +-Y)."""
    _, _, _, Vector = _bm_tools()
    c = Vector(pos)
    _, u, v = _ortho_basis(tang, up)
    fw = half_w * fuller_w
    raw = [
        (half_w, 0.0),
        (fw, half_thick * 0.72),
        (0.0, half_thick),
        (-fw, half_thick * 0.72),
        (-half_w, 0.0),
        (-fw, -half_thick * 0.72),
        (0.0, -half_thick),
        (fw, -half_thick * 0.72),
    ]
    return [c + u * pu + v * pv for pu, pv in raw]


def _add_tube(bm, pts, radii, seg=10, up=(0.0, 0.0, 1.0), closed=False):
    rings = []
    n = len(pts)
    for i, p in enumerate(pts):
        if closed:
            p_prev = pts[(i - 1) % n]
            p_next = pts[(i + 1) % n]
            tang = (p_next[0] - p_prev[0], p_next[1] - p_prev[1], p_next[2] - p_prev[2])
        else:
            tang = (
                (pts[1][0] - p[0], pts[1][1] - p[1], pts[1][2] - p[2])
                if i == 0
                else ((p[0] - pts[i - 1][0], p[1] - pts[i - 1][1], p[2] - pts[i - 1][2])
                      if i == n - 1
                      else (pts[i + 1][0] - pts[i - 1][0], pts[i + 1][1] - pts[i - 1][1], pts[i + 1][2] - pts[i - 1][2]))
            )
        r = radii[i]
        rx, ry = (r[0], r[1]) if isinstance(r, (tuple, list)) else (r, r)
        rings.append(_ring_circle(p, tang, rx, ry, seg=seg, up=up))
    _add_loft_profiles(bm, rings, cap_start=not closed, cap_end=not closed, closed_loop=closed)


def _add_chamfer_box(bm, center, size, bevel=0.004, rot_deg=(0.0, 0.0, 0.0)):
    bmesh, Euler, Matrix, Vector = _bm_tools()
    b0 = bmesh.new()
    bmesh.ops.create_cube(b0, size=1.0)
    bmesh.ops.scale(b0, vec=Vector(size), verts=b0.verts)
    if bevel > 1e-5:
        max_b = min(abs(size[0]), abs(size[1]), abs(size[2])) * 0.42
        bmesh.ops.bevel(b0, geom=list(b0.edges), offset=min(bevel, max_b), segments=2, affect="EDGES", clamp_overlap=True)
    xf = Matrix.Translation(Vector(center)) @ Euler([math.radians(a) for a in rot_deg], "XYZ").to_matrix().to_4x4()
    bmesh.ops.transform(b0, matrix=xf, verts=b0.verts)
    _merge_bm(bm, b0)


def _add_sphere(bm, center, radius_xyz, seg=12, rings=8, rot_deg=(0.0, 0.0, 0.0)):
    bmesh, Euler, Matrix, Vector = _bm_tools()
    b0 = bmesh.new()
    bmesh.ops.create_uvsphere(b0, u_segments=seg, v_segments=rings, radius=1.0)
    rx, ry, rz = radius_xyz if isinstance(radius_xyz, (tuple, list)) else (radius_xyz, radius_xyz, radius_xyz)
    bmesh.ops.scale(b0, vec=Vector((rx, ry, rz)), verts=b0.verts)
    xf = Matrix.Translation(Vector(center)) @ Euler([math.radians(a) for a in rot_deg], "XYZ").to_matrix().to_4x4()
    bmesh.ops.transform(b0, matrix=xf, verts=b0.verts)
    _merge_bm(bm, b0)


def _add_lathe(bm, profile_rz, seg=20, offset=(0.0, 0.0, 0.0), rot_deg=(0.0, 0.0, 0.0), close_loop=False):
    bmesh, Euler, Matrix, Vector = _bm_tools()
    b0 = bmesh.new()
    rings = []
    # Interior pole-avoidance clamp for manifold caps
    pts = [(max(0.0, float(r)), float(z)) for r, z in profile_rz]
    open_bot = (not close_loop) and (pts[0][0] < 1e-4)
    open_top = (not close_loop) and (pts[-1][0] < 1e-4)
    core = pts[1:-1] if (open_bot and open_top and len(pts) > 2) else (pts[1:] if open_bot else (pts[:-1] if open_top else pts))
    for r, z in core:
        rr = max(0.001, r)
        ring = []
        for i in range(seg):
            a = 2.0 * math.pi * i / seg
            ring.append(b0.verts.new(Vector((rr * math.cos(a), rr * math.sin(a), z))))
        rings.append(ring)
    for k in range(len(rings) - 1):
        ra, rb = rings[k], rings[k + 1]
        for i in range(seg):
            inext = (i + 1) % seg
            b0.faces.new((ra[i], ra[inext], rb[inext], rb[i]))
    if close_loop and len(rings) >= 3:
        ra, rb = rings[-1], rings[0]
        for i in range(seg):
            inext = (i + 1) % seg
            b0.faces.new((ra[i], ra[inext], rb[inext], rb[i]))
    elif len(rings) >= 1:
        if open_bot:
            vc = b0.verts.new(Vector((0.0, 0.0, pts[0][1])))
            for i in range(seg):
                b0.faces.new((vc, rings[0][(i + 1) % seg], rings[0][i]))
        elif len(rings[0]) > 4:
            vc = b0.verts.new(sum((v.co for v in rings[0]), Vector()) / seg)
            for i in range(seg):
                b0.faces.new((vc, rings[0][(i + 1) % seg], rings[0][i]))
        else:
            b0.faces.new(list(reversed(rings[0])))
        if open_top:
            vc = b0.verts.new(Vector((0.0, 0.0, pts[-1][1])))
            for i in range(seg):
                b0.faces.new((vc, rings[-1][i], rings[-1][(i + 1) % seg]))
        elif len(rings[-1]) > 4:
            vc = b0.verts.new(sum((v.co for v in rings[-1]), Vector()) / seg)
            for i in range(seg):
                b0.faces.new((vc, rings[-1][i], rings[-1][(i + 1) % seg]))
        else:
            b0.faces.new(rings[-1])
    xf = Matrix.Translation(Vector(offset)) @ Euler([math.radians(a) for a in rot_deg], "XYZ").to_matrix().to_4x4()
    bmesh.ops.transform(b0, matrix=xf, verts=b0.verts)
    _merge_bm(bm, b0)


def _merge_bm(dst, src):
    vert_map = {}
    for v in src.verts:
        vert_map[v] = dst.verts.new(v.co)
    for f in src.faces:
        try:
            dst.faces.new([vert_map[v] for v in f.verts])
        except ValueError:
            pass
    src.free()


# ---------------------------------------------------------------------------
# Weapons & Shields (12 Presets)
# ---------------------------------------------------------------------------

def _build_sword(bm, bname, p):
    L = float(p.get("blade_len", 0.90))
    bw = float(p.get("blade_w", 0.072))
    hl = float(p.get("handle_len", 0.22))
    gw = float(p.get("guard_w", 0.26))

    if bname == "sword_blade":
        # Double-bevel diamond blade tapering from ricasso to keen point
        specs = [
            ((0, 0, hl + 0.015), bw * 0.48, 0.010, 0.25),
            ((0, 0, hl + 0.090), bw * 0.50, 0.011, 0.22),
            ((0, 0, hl + L * 0.45), bw * 0.46, 0.0095, 0.22),
            ((0, 0, hl + L * 0.78), bw * 0.38, 0.0078, 0.20),
            ((0, 0, hl + L * 0.92), bw * 0.22, 0.0050, 0.16),
            ((0, 0, hl + L), 0.0025, 0.0018, 0.10),
        ]
        rings = [_ring_blade_diamond(pos, (0, 0, 1), hw, ht, fw) for pos, hw, ht, fw in specs]
        _add_loft_profiles(bm, rings, cap_start=True, cap_end=True)

    elif bname == "sword_fuller":
        # Raised engraved fuller channel spine & ricasso collar
        _add_chamfer_box(bm, (0, 0, hl + L * 0.40), (bw * 0.24, 0.0185, L * 0.66), bevel=0.0025)
        _add_chamfer_box(bm, (0, 0, hl + 0.045), (bw * 0.64, 0.022, 0.045), bevel=0.003)

    elif bname == "sword_guard":
        # Sculpted swept crossguard quillons with flared finials & shield ecusson
        pts = [
            (-gw * 0.52, 0, hl - 0.016), (-gw * 0.36, 0, hl - 0.004), (-gw * 0.14, 0, hl + 0.004),
            (0.0, 0, hl + 0.008),
            (gw * 0.14, 0, hl + 0.004), (gw * 0.36, 0, hl - 0.004), (gw * 0.52, 0, hl - 0.016),
        ]
        rads = [(0.022, 0.022), (0.013, 0.014), (0.018, 0.018), (0.024, 0.024), (0.018, 0.018), (0.013, 0.014), (0.022, 0.022)]
        rings = [_ring_chamfer_rect(pt, (1, 0, 0), rx, ry, up=(0, 0, 1)) for pt, (rx, ry) in zip(pts, rads)]
        _add_loft_profiles(bm, rings, cap_start=True, cap_end=True)
        _add_chamfer_box(bm, (0, 0, hl), (0.068, 0.046, 0.048), bevel=0.006)
        _add_lathe(bm, [(0.0, -0.042), (0.014, -0.042), (0.036, -0.022), (0.038, 0.0), (0.024, 0.018), (0.018, 0.024), (0.0, 0.024)], seg=14, offset=(0, 0, 0.0))

    elif bname == "sword_grip":
        # Ergonomic leather ribbed grip with coiled waist rings
        prof = []
        steps = 12
        for i in range(steps + 1):
            t = i / steps
            z = 0.020 + t * (hl - 0.032)
            bulge = math.sin(t * math.pi) * 0.004 + (0.0018 if i % 2 == 1 else 0.0)
            prof.append((0.016 + bulge, z))
        _add_lathe(bm, [(0.0, 0.020)] + prof + [(0.0, hl - 0.012)], seg=14)


def _build_shield(bm, bname, p):
    R = float(p.get("radius", 0.42))
    # Kite-round heater crest facing -Y with subtle convex camber
    if bname == "shield_body":
        # Concentric domed planked body facing -Y
        rings = []
        for s_frac, y_off in ((0.96, 0.012), (0.72, -0.010), (0.42, -0.026)):
            ring = []
            for i in range(24):
                a = 2.0 * math.pi * i / 24
                z_mod = 1.05 if math.sin(a) < 0 else 0.96
                ring.append((math.cos(a) * R * s_frac, y_off, math.sin(a) * R * s_frac * z_mod))
            rings.append(ring)
        _add_loft_profiles(bm, rings, cap_start=True, cap_end=True)
        # Rear leather grip handle + arm strap
        _add_chamfer_box(bm, (0, 0.045, 0), (0.032, 0.035, R * 0.45), bevel=0.005)
        _add_chamfer_box(bm, (0, 0.038, R * 0.25), (R * 0.36, 0.022, 0.042), bevel=0.004)

    elif bname == "shield_rim":
        # Heavy riveted iron outer bevel rim
        rings = []
        for off_r, off_y in ((R * 0.93, -0.012), (R * 1.03, -0.018), (R * 1.04, 0.016), (R * 0.93, 0.020)):
            ring = []
            for i in range(24):
                a = 2.0 * math.pi * i / 24
                z_mod = 1.05 if math.sin(a) < 0 else 0.96
                ring.append((math.cos(a) * off_r, off_y, math.sin(a) * off_r * z_mod))
            rings.append(ring)
        # Stitch closed cross-section around circumference
        b_rings = [[bm.verts.new(pt) for pt in r] for r in rings]
        for k in range(4):
            ra, rb = b_rings[k], b_rings[(k + 1) % 4]
            for i in range(24):
                inext = (i + 1) % 24
                bm.faces.new((ra[i], ra[inext], rb[inext], rb[i]))
        for i in range(12):
            a = 2.0 * math.pi * i / 12
            z_mod = 1.05 if math.sin(a) < 0 else 0.96
            _add_sphere(bm, (math.cos(a) * R * 0.985, -0.022, math.sin(a) * R * 0.985 * z_mod), 0.012, seg=8, rings=4)

    elif bname == "shield_boss":
        # Fluted central umbo dome & cruciform steel reinforcement straps
        _add_lathe(bm, [(0.0, -0.020), (R * 0.28, -0.020), (R * 0.26, -0.042), (R * 0.14, -0.075), (0.04, -0.095), (0.0, -0.098)], seg=16, rot_deg=[-90, 0, 0], offset=(0, 0, 0))
        _add_chamfer_box(bm, (0, -0.032, 0), (0.056, 0.016, R * 1.88), bevel=0.004)
        _add_chamfer_box(bm, (0, -0.032, 0), (R * 1.84, 0.016, 0.056), bevel=0.004)


def _build_axe(bm, bname, p):
    L = float(p.get("handle", 0.90))
    bl = float(p.get("blade", 0.22))
    if bname == "axe_haft":
        pts = [(0, 0, 0.02), (0, 0, L * 0.28), (-0.012, 0, L * 0.56), (-0.006, 0, L * 0.82), (0, 0, L + 0.05)]
        rings = [_ring_chamfer_rect(pt, (0, 0, 1), rx, ry) for pt, (rx, ry) in zip(pts, [(0.022, 0.018), (0.020, 0.016), (0.021, 0.017), (0.024, 0.019), (0.026, 0.022)])]
        _add_loft_profiles(bm, rings, cap_start=True, cap_end=True)
    elif bname == "axe_blade":
        # Swept bearded bearded-axe cheek -> sharp crescent edge
        rings = []
        edge_pts = [
            (0.020, 0.0, L - 0.08, 0.016, 0.050),
            (0.095, 0.0, L - 0.08, 0.012, 0.082),
            (0.165, 0.0, L - 0.075, 0.007, 0.125),
            (0.020 + bl, 0.0, L - 0.070, 0.0022, 0.150),
        ]
        for x, y, z, hy, hz in edge_pts:
            rings.append(_ring_blade_diamond((x, y, z), (1, 0, 0), hz, hy, fuller_w=0.35, up=(0, -1, 0)))
        _add_loft_profiles(bm, rings, cap_start=True, cap_end=True)
    elif bname == "axe_socket":
        _add_chamfer_box(bm, (-0.008, 0, L - 0.06), (0.078, 0.052, 0.115), bevel=0.006)
        _add_chamfer_box(bm, (-0.058, 0, L - 0.06), (0.042, 0.042, 0.082), bevel=0.005)
        _add_lathe(bm, [(0.0, -0.015), (0.032, -0.005), (0.028, 0.025), (0.0, 0.025)], seg=12)


def _build_war_hammer(bm, bname, p):
    L = float(p.get("handle", 1.0))
    if bname in ("wh_haft", "war_hammer_haft"):
        _add_tube(bm, [(0, 0, 0.0), (0, 0, L * 0.45), (0, 0, L + 0.08)], [(0.023, 0.020), (0.021, 0.018), (0.025, 0.022)], seg=10)
        _add_chamfer_box(bm, (0, 0, 0.14), (0.048, 0.044, 0.24), bevel=0.005)
    elif bname in ("wh_head", "war_hammer_head"):
        # Chamfered octagonal anvil face + stepped crown
        _add_chamfer_box(bm, (0.02, 0, L + 0.01), (0.18, 0.095, 0.11), bevel=0.008)
        _add_chamfer_box(bm, (0.125, 0, L + 0.01), (0.045, 0.110, 0.125), bevel=0.007)
        for dx, dz in ((0.148, 0.036), (0.148, -0.036), (0.148, 0.0)):
            _add_chamfer_box(bm, (dx, 0, L + 0.01 + dz), (0.018, 0.088, 0.020), bevel=0.003)
    elif bname in ("wh_spike", "war_hammer_spike"):
        # Curved armor-piercing beak + socket collar + butt spike
        _add_tube(bm, [(-0.07, 0, L + 0.01), (-0.15, 0, L + 0.025), (-0.23, 0, L - 0.015)], [0.032, 0.019, 0.003], seg=8)
        _add_chamfer_box(bm, (0, 0, L - 0.065), (0.064, 0.064, 0.08), bevel=0.005)
        _add_lathe(bm, [(0.0, -0.04), (0.008, -0.02), (0.032, 0.01), (0.0, 0.03)], seg=10)


def _build_mace(bm, bname, p):
    L = float(p.get("handle", 0.72))
    if bname == "mace_haft":
        _add_tube(bm, [(0, 0, 0.0), (0, 0, L * 0.5), (0, 0, L + 0.04)], [0.021, 0.019, 0.024], seg=10)
        _add_chamfer_box(bm, (0, 0, 0.12), (0.044, 0.044, 0.22), bevel=0.005)
    elif bname == "mace_core":
        _add_sphere(bm, (0, 0, L + 0.085), (0.055, 0.055, 0.075), seg=14, rings=8)
        _add_lathe(bm, [(0.0, L + 0.145), (0.026, L + 0.155), (0.003, L + 0.225), (0.0, L + 0.225)], seg=10)
        _add_lathe(bm, [(0.0, -0.025), (0.028, 0.0), (0.022, 0.03), (0.0, 0.03)], seg=10)
    elif bname == "mace_flanges":
        # 6 sharp gothic flanges radially arrayed around core
        for i in range(6):
            a = 2.0 * math.pi * i / 6
            ux, uy = math.cos(a), math.sin(a)
            pts = [
                (ux * 0.035, uy * 0.035, L + 0.01),
                (ux * 0.095, uy * 0.095, L + 0.055),
                (ux * 0.105, uy * 0.105, L + 0.105),
                (ux * 0.040, uy * 0.040, L + 0.155),
            ]
            rings = [_ring_chamfer_rect(pt, (0, 0, 1), 0.016, 0.012, up=(ux, uy, 0)) for pt in pts]
            _add_loft_profiles(bm, rings, cap_start=True, cap_end=True)


def _build_spear(bm, bname, p):
    L = float(p.get("length", 2.0))
    if bname == "spear_shaft":
        _add_tube(bm, [(0, 0, 0.0), (0, 0, L * 0.5), (0, 0, L)], [0.017, 0.018, 0.019], seg=12)
        _add_chamfer_box(bm, (0, 0, 0.90), (0.040, 0.040, 0.30), bevel=0.005)
    elif bname == "spear_tip":
        specs = [
            ((0, 0, L + 0.04), 0.022, 0.012, 0.25),
            ((0, 0, L + 0.10), 0.052, 0.014, 0.22),
            ((0, 0, L + 0.18), 0.040, 0.010, 0.20),
            ((0, 0, L + 0.28), 0.018, 0.006, 0.16),
            ((0, 0, L + 0.34), 0.002, 0.002, 0.10),
        ]
        rings = [_ring_blade_diamond(pos, (0, 0, 1), hw, ht, fw) for pos, hw, ht, fw in specs]
        _add_loft_profiles(bm, rings, cap_start=True, cap_end=True)
    elif bname == "spear_socket":
        _add_lathe(bm, [(0.0, L - 0.06), (0.022, L - 0.05), (0.028, L), (0.048, L + 0.02), (0.022, L + 0.045), (0.0, L + 0.045)], seg=12)
        _add_lathe(bm, [(0.0, -0.08), (0.003, -0.07), (0.022, 0.0), (0.0, 0.01)], seg=10)


def _build_dagger(bm, bname, p):
    b = float(p.get("blade_len", 0.26))
    if bname == "dagger_blade":
        specs = [
            ((0, 0, 0.11), 0.026, 0.0065, 0.28),
            ((0, 0, 0.11 + b * 0.45), 0.022, 0.0055, 0.24),
            ((0, 0, 0.11 + b * 0.82), 0.012, 0.0035, 0.18),
            ((0, 0, 0.11 + b), 0.0015, 0.0015, 0.10),
        ]
        rings = [_ring_blade_diamond(pos, (0, 0, 1), hw, ht, fw) for pos, hw, ht, fw in specs]
        _add_loft_profiles(bm, rings, cap_start=True, cap_end=True)
    elif bname == "dagger_guard":
        _add_chamfer_box(bm, (0, 0, 0.11), (0.108, 0.024, 0.018), bevel=0.004)
        _add_sphere(bm, (-0.056, 0, 0.106), 0.012, seg=8, rings=6)
        _add_sphere(bm, (0.056, 0, 0.106), 0.012, seg=8, rings=6)
        _add_lathe(bm, [(0.0, -0.024), (0.020, -0.008), (0.016, 0.014), (0.0, 0.014)], seg=12)
    elif bname == "dagger_grip":
        _add_lathe(bm, [(0.0, 0.012), (0.013, 0.016), (0.016, 0.055), (0.013, 0.102), (0.0, 0.104)], seg=12)


def _build_bow(bm, bname, p):
    H = float(p.get("height", 1.50))
    draw = float(p.get("draw", 0.18))
    limb_ts = (0.10, 0.21, 0.32, 0.44, 0.56, 0.68, 0.80, 0.90, 1.0)
    limb_rads = [
        (0.020, 0.016), (0.019, 0.0145), (0.018, 0.013), (0.0165, 0.0115),
        (0.015, 0.010), (0.0135, 0.009), (0.012, 0.008), (0.010, 0.0075), (0.008, 0.007),
    ]
    if bname == "bow_limb_upper":
        pts = [(0, draw * (t ** 2), t * H * 0.5) for t in limb_ts]
        rings = [_ring_chamfer_rect(pt, (0, 0, 1), rx, ry, up=(0, 1, 0)) for pt, (rx, ry) in zip(pts, limb_rads)]
        _add_loft_profiles(bm, rings, cap_start=True, cap_end=True)
    elif bname == "bow_limb_lower":
        pts = [(0, draw * (t ** 2), -t * H * 0.5) for t in limb_ts]
        rings = [_ring_chamfer_rect(pt, (0, 0, -1), rx, ry, up=(0, 1, 0)) for pt, (rx, ry) in zip(pts, limb_rads)]
        _add_loft_profiles(bm, rings, cap_start=True, cap_end=True)
    elif bname == "bow_riser":
        _add_tube(bm, [(0, 0, -0.14 * H), (0, -0.015, -0.04), (0, -0.015, 0.04), (0, 0, 0.14 * H)], [(0.018, 0.018), (0.022, 0.026), (0.022, 0.026), (0.018, 0.018)], seg=12)
    elif bname == "bow_handle_grip":
        _add_chamfer_box(bm, (0, -0.015, 0), (0.044, 0.052, 0.16), bevel=0.006)
    elif bname == "bow_string":
        zs = [(-0.495 + i * (0.990 / 8.0)) * H for i in range(9)]
        pts = [(0, draw + (0.003 if i == 4 else 0.0), z) for i, z in enumerate(zs)]
        _add_tube(bm, pts, [0.0042] * 9, seg=10)
    elif bname in ("bow_arrow", "Loaded_Arrow"):
        _add_tube(bm, [(0.022, draw, 0.02), (0.022, -0.46, 0.02)], [0.0045, 0.0042], seg=8)
        rings = [
            _ring_blade_diamond((0.022, -0.45, 0.02), (0, -1, 0), 0.014, 0.003, up=(0, 0, 1)),
            _ring_blade_diamond((0.022, -0.52, 0.02), (0, -1, 0), 0.002, 0.002, up=(0, 0, 1)),
        ]
        _add_loft_profiles(bm, rings, cap_start=True, cap_end=True)
        for ang in (0.0, 120.0, 240.0):
            _add_chamfer_box(bm, (0.022, draw - 0.06, 0.02), (0.002, 0.08, 0.016), bevel=0.0005, rot_deg=[0, ang, 0])


def _build_crossbow(bm, bname, p):
    W = float(p.get("width", 0.64))
    if bname == "crossbow_stock":
        pts = [(0, -0.34, 0.025), (0, -0.10, 0.022), (0, 0.12, 0.012), (0, 0.28, -0.025), (0, 0.36, -0.055)]
        rads = [(0.026, 0.024), (0.028, 0.028), (0.025, 0.030), (0.022, 0.044), (0.020, 0.058)]
        rings = [_ring_chamfer_rect(pt, (0, 1, 0), rx, ry) for pt, (rx, ry) in zip(pts, rads)]
        _add_loft_profiles(bm, rings, cap_start=True, cap_end=True)
        _add_chamfer_box(bm, (0, 0.08, -0.045), (0.036, 0.052, 0.105), bevel=0.005, rot_deg=[-16, 0, 0])
    elif bname == "crossbow_bolt_rail":
        _add_chamfer_box(bm, (0, -0.10, 0.052), (0.044, 0.44, 0.016), bevel=0.003)
        _add_chamfer_box(bm, (0, 0.06, 0.058), (0.046, 0.06, 0.026), bevel=0.004)
    elif bname == "crossbow_prod_L":
        pts = [(0.03, -0.26, 0.028), (W * 0.18, -0.24, 0.030), (W * 0.36, -0.17, 0.032), (W * 0.50, -0.06, 0.035)]
        rings = [_ring_chamfer_rect(pt, (1, 0.4, 0), rx, ry) for pt, (rx, ry) in zip(pts, [(0.018, 0.014), (0.016, 0.012), (0.012, 0.010), (0.009, 0.008)])]
        _add_loft_profiles(bm, rings, cap_start=True, cap_end=True)
    elif bname == "crossbow_prod_R":
        pts = [(-0.03, -0.26, 0.028), (-W * 0.18, -0.24, 0.030), (-W * 0.36, -0.17, 0.032), (-W * 0.50, -0.06, 0.035)]
        rings = [_ring_chamfer_rect(pt, (-1, 0.4, 0), rx, ry) for pt, (rx, ry) in zip(pts, [(0.018, 0.014), (0.016, 0.012), (0.012, 0.010), (0.009, 0.008)])]
        _add_loft_profiles(bm, rings, cap_start=True, cap_end=True)
    elif bname == "crossbow_string":
        xs = [(-0.49 + i * (0.98 / 6.0)) * W for i in range(7)]
        pts = [(x, -0.055 if i == 3 else -0.060, 0.042 if i == 3 else 0.035) for i, x in enumerate(xs)]
        _add_tube(bm, pts, [0.0045 if i == 3 else 0.004 for i in range(7)], seg=8)
    elif bname == "crossbow_trigger":
        _add_chamfer_box(bm, (0, 0.095, -0.020), (0.012, 0.018, 0.052), bevel=0.002)
    elif bname == "crossbow_stirrup":
        _add_tube(bm, [(-0.04, -0.34, 0.015), (-0.05, -0.43, -0.02), (0.0, -0.45, -0.035), (0.05, -0.43, -0.02), (0.04, -0.34, 0.015)], [0.008] * 5, seg=8)
    elif bname in ("crossbow_bolt", "Loaded_Bolt"):
        _add_tube(bm, [(0.0, -0.04, 0.064), (0.0, -0.36, 0.064)], [0.0055, 0.005], seg=8)
        rings = [
            _ring_blade_diamond((0.0, -0.35, 0.064), (0, -1, 0), 0.016, 0.004, up=(0, 0, 1)),
            _ring_blade_diamond((0.0, -0.42, 0.064), (0, -1, 0), 0.002, 0.002, up=(0, 0, 1)),
        ]
        _add_loft_profiles(bm, rings, cap_start=True, cap_end=True)


def _build_staff(bm, bname, p):
    H = float(p.get("height", 1.80))
    z0 = -0.82
    zt = H - 0.85
    if bname == "staff_shaft":
        pts = [(0, 0, z0), (0, 0, z0 + 0.5), (0.015, 0, 0.0), (-0.012, 0, zt * 0.65), (0, 0, zt)]
        rads = [0.018, 0.022, 0.021, 0.024, 0.028]
        _add_tube(bm, pts, rads, seg=12)
    elif bname == "staff_wrap":
        _add_lathe(bm, [(0.0, -0.14), (0.026, -0.12), (0.028, 0.0), (0.026, 0.14), (0.0, 0.15)], seg=12)
    elif bname == "staff_crown":
        _add_lathe(bm, [(0.0, zt - 0.05), (0.034, zt - 0.04), (0.048, zt + 0.02), (0.032, zt + 0.05), (0.0, zt + 0.05)], seg=12)
        for i in range(4):
            a = 2.0 * math.pi * i / 4
            cx, cy = math.cos(a), math.sin(a)
            pts = [(cx * 0.035, cy * 0.035, zt + 0.02), (cx * 0.095, cy * 0.095, zt + 0.14), (cx * 0.045, cy * 0.045, zt + 0.27)]
            _add_tube(bm, pts, [0.014, 0.012, 0.004], seg=8)
    elif bname == "staff_orb":
        _add_sphere(bm, (0, 0, zt + 0.16), 0.068, seg=16, rings=10)
    elif bname == "staff_ring_inner":
        # Tilted arcane brass gimbal ring
        ring_pts = [(0.092 * math.cos(2 * math.pi * i / 20), 0.092 * math.sin(2 * math.pi * i / 20), zt + 0.16 + 0.025 * math.sin(2 * math.pi * i / 20)) for i in range(20)]
        _add_tube(bm, ring_pts, [0.007] * 20, seg=6, closed=True)
    elif bname == "staff_ring_outer":
        ring_pts = [(0.124 * math.cos(2 * math.pi * i / 24), 0.124 * math.sin(2 * math.pi * i / 24), zt + 0.16 - 0.035 * math.cos(2 * math.pi * i / 24)) for i in range(24)]
        _add_tube(bm, ring_pts, [0.008] * 24, seg=6, closed=True)


def _build_flintlock(bm, bname, p):
    if bname == "pistol_stock":
        pts = [(0, -0.25, 0.065), (0, -0.06, 0.062), (0, 0.04, 0.045), (0, 0.11, 0.005), (0, 0.15, -0.065)]
        rads = [(0.016, 0.018), (0.022, 0.024), (0.024, 0.026), (0.021, 0.028), (0.026, 0.032)]
        rings = [_ring_chamfer_rect(pt, (0, 1, 0), rx, ry) for pt, (rx, ry) in zip(pts, rads)]
        _add_loft_profiles(bm, rings, cap_start=True, cap_end=True)
        _add_sphere(bm, (0, 0.155, -0.072), (0.028, 0.028, 0.032), seg=12, rings=8)
    elif bname == "pistol_barrel":
        _add_lathe(bm, [(0.0, -0.29), (0.022, -0.285), (0.022, -0.25), (0.016, -0.24), (0.018, 0.02), (0.020, 0.04), (0.0, 0.04)], seg=12, rot_deg=[-90, 0, 0], offset=(0, 0, 0.088))
    elif bname == "pistol_lockplate":
        _add_chamfer_box(bm, (0.020, -0.01, 0.068), (0.012, 0.095, 0.036), bevel=0.003)
        _add_chamfer_box(bm, (0, 0.035, 0.006), (0.018, 0.075, 0.042), bevel=0.003)
    elif bname == "pistol_hammer":
        _add_tube(bm, [(0.024, 0.025, 0.078), (0.025, 0.038, 0.115), (0.022, 0.008, 0.138)], [0.009, 0.007, 0.008], seg=8)
    elif bname == "pistol_frizzen":
        _add_chamfer_box(bm, (0.024, -0.032, 0.116), (0.010, 0.016, 0.044), bevel=0.002, rot_deg=[-12, 0, 0])
    elif bname == "pistol_trigger":
        _add_chamfer_box(bm, (0, 0.032, 0.008), (0.008, 0.014, 0.036), bevel=0.002, rot_deg=[18, 0, 0])
    elif bname == "pistol_ramrod":
        _add_tube(bm, [(0, -0.04, 0.044), (0, -0.26, 0.048)], [0.0055, 0.005], seg=8)


def _build_blaster(bm, bname, p):
    if bname == "blaster_body":
        _add_chamfer_box(bm, (0, -0.05, 0.065), (0.058, 0.28, 0.092), bevel=0.008)
        _add_chamfer_box(bm, (0, -0.20, 0.055), (0.046, 0.14, 0.068), bevel=0.006)
    elif bname == "blaster_grip":
        _add_chamfer_box(bm, (0, 0.075, -0.035), (0.042, 0.058, 0.135), bevel=0.007, rot_deg=[-16, 0, 0])
        _add_chamfer_box(bm, (0, 0.015, 0.005), (0.022, 0.075, 0.045), bevel=0.003)
    elif bname == "blaster_barrel":
        _add_lathe(bm, [(0.0, -0.36), (0.026, -0.355), (0.026, -0.30), (0.020, -0.29), (0.024, -0.18), (0.0, -0.18)], seg=14, rot_deg=[-90, 0, 0], offset=(0, 0, 0.072))
    elif bname == "blaster_slide":
        _add_chamfer_box(bm, (0, -0.06, 0.112), (0.048, 0.18, 0.024), bevel=0.005)
    elif bname == "blaster_vents":
        for vy in (-0.14, -0.185, -0.23):
            _add_chamfer_box(bm, (0, vy, 0.076), (0.066, 0.024, 0.050), bevel=0.003)
    elif bname == "blaster_cell":
        _add_lathe(bm, [(0.0, -0.12), (0.018, -0.115), (0.018, 0.02), (0.0, 0.025)], seg=12, rot_deg=[-90, 0, 0], offset=(0, 0, 0.118))
    elif bname == "blaster_trigger":
        _add_chamfer_box(bm, (0, 0.022, 0.002), (0.009, 0.016, 0.036), bevel=0.002, rot_deg=[20, 0, 0])


# ---------------------------------------------------------------------------
# Tools, Props, Nature & Architecture (16 Presets)
# ---------------------------------------------------------------------------

def _build_hammer(bm, bname, p):
    L = float(p.get("handle", 0.36))
    if bname == "hammer_handle":
        _add_tube(bm, [(0, 0, 0.0), (0, 0, L * 0.45), (0, 0, L + 0.02)], [(0.019, 0.015), (0.015, 0.013), (0.018, 0.015)], seg=10)
    elif bname == "hammer_head":
        _add_chamfer_box(bm, (0.015, 0, L + 0.02), (0.115, 0.038, 0.042), bevel=0.005)
        _add_chamfer_box(bm, (0.078, 0, L + 0.02), (0.026, 0.044, 0.046), bevel=0.005)
        _add_tube(bm, [(-0.040, 0, L + 0.025), (-0.075, 0, L + 0.018), (-0.098, 0, L - 0.010)], [(0.018, 0.014), (0.014, 0.010), (0.004, 0.008)], seg=8)


def _build_pickaxe(bm, bname, p):
    L = float(p.get("handle", 0.90))
    span = float(p.get("span", 0.62))
    if bname == "pickaxe_handle":
        _add_tube(bm, [(0, 0, 0.0), (0, 0, L * 0.5), (0, 0, L + 0.06)], [(0.022, 0.018), (0.020, 0.017), (0.025, 0.022)], seg=10)
    elif bname == "pickaxe_head":
        # Arched dual-pick blade with collar socket
        pts = [(-span * 0.5, 0, L - 0.035), (-span * 0.25, 0, L + 0.032), (0, 0, L + 0.050), (span * 0.25, 0, L + 0.032), (span * 0.5, 0, L - 0.035)]
        rads = [(0.004, 0.005), (0.016, 0.020), (0.026, 0.032), (0.016, 0.020), (0.004, 0.005)]
        rings = [_ring_chamfer_rect(pt, (1, 0, 0), rx, ry, up=(0, 0, 1)) for pt, (rx, ry) in zip(pts, rads)]
        _add_loft_profiles(bm, rings, cap_start=True, cap_end=True)
        _add_chamfer_box(bm, (0, 0, L + 0.045), (0.068, 0.056, 0.068), bevel=0.005)


def _build_shovel(bm, bname, p):
    L = float(p.get("handle", 1.0))
    if bname == "shovel_handle":
        _add_tube(bm, [(0, 0, 0.28), (0, 0, L + 0.22)], [0.019, 0.018], seg=10)
        _add_chamfer_box(bm, (0, 0, L + 0.25), (0.135, 0.032, 0.034), bevel=0.006)
        _add_chamfer_box(bm, (-0.052, 0, L + 0.21), (0.018, 0.024, 0.08), bevel=0.003)
        _add_chamfer_box(bm, (0.052, 0, L + 0.21), (0.018, 0.024, 0.08), bevel=0.003)
    elif bname == "shovel_blade":
        # Concave spade scoop with collar neck
        rings = [
            _ring_chamfer_rect((0, 0, 0.28), (0, 0, 1), 0.024, 0.022),
            _ring_chamfer_rect((0, -0.006, 0.23), (0, 0, 1), 0.095, 0.010),
            _ring_chamfer_rect((0, -0.012, 0.11), (0, 0, 1), 0.105, 0.007),
            _ring_chamfer_rect((0, -0.004, 0.0), (0, 0, 1), 0.014, 0.004),
        ]
        _add_loft_profiles(bm, rings, cap_start=True, cap_end=True)


def _build_wrench(bm, bname, p):
    L = float(p.get("length", 0.26))
    if bname == "wrench_body":
        bmesh, _, _, Vector = _bm_tools()
        # 1) Top 15-deg angled horseshoe open-end C-head (single continuous 15-station loft)
        ang15 = math.radians(15.0)
        ca, sa = math.cos(ang15), math.sin(ang15)

        def _rot15(pt_xz):
            x, z = pt_xz
            return (x * ca + z * sa, -x * sa + z * ca + L + 0.010)

        stations = [
            ((-0.012, 0.028), (-0.017, 0.029)),
            ((-0.012, 0.018), (-0.025, 0.021)),
            ((-0.012, 0.008), (-0.031, 0.012)),
            ((-0.012, -0.002), (-0.033, 0.002)),
        ]
        for k in range(1, 8):
            a = math.pi + k * (math.pi / 8.0)
            stations.append((
                (0.012 * math.cos(a), -0.002 + 0.012 * math.sin(a)),
                (0.033 * math.cos(a), -0.004 + 0.026 * math.sin(a)),
            ))
        stations.extend([
            ((0.012, -0.002), (0.033, 0.002)),
            ((0.012, 0.008), (0.031, 0.011)),
            ((0.012, 0.017), (0.025, 0.019)),
            ((0.012, 0.025), (0.017, 0.026)),
        ])

        hy = 0.0065
        ch_y = 0.0016
        head_rings = []
        for in_xz, out_xz in stations:
            ax, az = _rot15(in_xz)
            bx, bz = _rot15(out_xz)
            dx, dz = bx - ax, bz - az
            dl = max(1e-5, math.hypot(dx, dz))
            tx, tz = dx / dl, dz / dl
            ch_xz = min(0.0016, dl * 0.28)
            head_rings.append([
                (ax + tx * ch_xz, -hy, az + tz * ch_xz),
                (bx - tx * ch_xz, -hy, bz - tz * ch_xz),
                (bx, -hy + ch_y, bz),
                (bx, hy - ch_y, bz),
                (bx - tx * ch_xz, hy, bz - tz * ch_xz),
                (ax + tx * ch_xz, hy, az + tz * ch_xz),
                (ax, hy - ch_y, az),
                (ax, -hy + ch_y, az),
            ])
        _add_loft_profiles(bm, head_rings, cap_start=True, cap_end=True)

        # 2) Waisted 9-station forged handle shaft connecting box-end ring to open-end throat
        handle_rings = []
        for i in range(9):
            t = i / 8.0
            z = 0.032 + t * max(0.04, (L - 0.008) - 0.032)
            half_w = 0.014 - 0.0038 * math.sin(t * math.pi) + 0.0028 * (t ** 2)
            half_y = 0.0052 - 0.0008 * math.sin(t * math.pi) + 0.0004 * (t ** 2)
            handle_rings.append(_ring_chamfer_rect((0.0, 0.0, z), (0.0, 0.0, 1.0), half_w, half_y, chamfer=0.20, up=(0.0, 1.0, 0.0)))
        _add_loft_profiles(bm, handle_rings, cap_start=True, cap_end=True)

        # 3) Bottom 12-point box-end chamfered closed-loop ring
        box_prof = [
            (0.0168, -0.0062), (0.0245, -0.0062), (0.0265, -0.0044), (0.0265, 0.0044),
            (0.0245, 0.0062), (0.0168, 0.0062), (0.0148, 0.0044), (0.0148, -0.0044),
        ]
        _add_lathe(bm, box_prof, seg=28, rot_deg=[90, 0, 0], offset=(0, 0, 0.012), close_loop=True)

    elif bname == "wrench_grip":
        bmesh, _, _, Vector = _bm_tools()
        # Slim dark recessed-panel I-beam inlay along forged shaft (zero coplanar overlap)
        _add_chamfer_box(bm, (0.0, 0.0, L * 0.48), (0.0105, 0.0100, L * 0.62), bevel=0.0018)
        # 24-segment closed-loop 12-point broached spline collar inside the bottom box-end ring
        rings = [[] for _ in range(4)]
        for i in range(24):
            a = 2.0 * math.pi * i / 24.0
            ca, sa = math.cos(a), math.sin(a)
            r_in = 0.0122 if (i % 2 == 0) else 0.0136
            r_out = 0.0154
            pts_sect = [
                (r_in * ca, -0.0064, 0.012 + r_in * sa),
                (r_out * ca, -0.0064, 0.012 + r_out * sa),
                (r_out * ca, 0.0064, 0.012 + r_out * sa),
                (r_in * ca, 0.0064, 0.012 + r_in * sa),
            ]
            for k in range(4):
                rings[k].append(bm.verts.new(Vector(pts_sect[k])))
        for k in range(4):
            ra, rb = rings[k], rings[(k + 1) % 4]
            for i in range(24):
                inext = (i + 1) % 24
                bm.faces.new((ra[i], ra[inext], rb[inext], rb[i]))


def _build_saw(bm, bname, p):
    L = float(p.get("length", 0.52))
    if bname == "saw_blade":
        # Tapered steel crosscut plate + chamfered D-spine teeth ridge
        n = 16
        rings_b = []
        for i in range(n + 1):
            t = i / n
            x = t * L
            h_top = 0.115 - t * 0.048
            rings_b.append([
                (x, -0.002, 0.0), (x, 0.002, 0.0),
                (x, 0.0025, h_top), (x, -0.0025, h_top),
            ])
        _add_loft_profiles(bm, rings_b, cap_start=True, cap_end=True)
        for i in range(n):
            tx = L * (i + 0.5) / n
            _add_chamfer_box(bm, (tx, 0, -0.008), (L / n * 0.55, 0.003, 0.016), bevel=0.0005, rot_deg=[0, 18, 0])
    elif bname == "saw_handle":
        _add_chamfer_box(bm, (-0.065, 0, 0.058), (0.125, 0.030, 0.118), bevel=0.007)
        for rz in (0.025, 0.090):
            _add_sphere(bm, (-0.015, 0, rz), (0.009, 0.018, 0.009), seg=8, rings=4)


def _build_torch(bm, bname, p):
    if bname == "torch_stick":
        _add_tube(bm, [(0, 0, 0.0), (0, 0, 0.48), (0, 0, 0.56)], [0.019, 0.024, 0.032], seg=10)
    elif bname == "torch_wrap":
        _add_lathe(bm, [(0.0, 0.44), (0.038, 0.45), (0.042, 0.52), (0.034, 0.58), (0.0, 0.59)], seg=12)
        _add_lathe(bm, [(0.0, 0.58), (0.046, 0.59), (0.050, 0.62), (0.0, 0.62)], seg=12)
    elif bname == "torch_flame":
        _add_lathe(bm, [(0.0, 0.59), (0.042, 0.63), (0.038, 0.69), (0.018, 0.76), (0.0, 0.82)], seg=12)


def _build_lantern(bm, bname, p):
    if bname == "lantern_base":
        _add_lathe(bm, [(0.0, 0.0), (0.072, 0.0), (0.070, 0.018), (0.058, 0.032), (0.0, 0.035)], seg=14)
    elif bname == "lantern_glass":
        _add_lathe(bm, [(0.0, 0.035), (0.050, 0.040), (0.056, 0.105), (0.050, 0.175), (0.0, 0.180)], seg=12)
    elif bname == "lantern_cage":
        for i in range(4):
            a = 2.0 * math.pi * i / 4 + math.pi * 0.25
            x, y = math.cos(a) * 0.062, math.sin(a) * 0.062
            _add_tube(bm, [(x, y, 0.025), (x * 1.05, y * 1.05, 0.105), (x, y, 0.188)], [0.005, 0.005, 0.005], seg=6)
    elif bname == "lantern_cap":
        _add_lathe(bm, [(0.0, 0.178), (0.068, 0.185), (0.056, 0.215), (0.025, 0.242), (0.016, 0.255), (0.0, 0.255)], seg=14)
    elif bname == "lantern_door":
        _add_chamfer_box(bm, (0.0, -0.056, 0.105), (0.052, 0.012, 0.125), bevel=0.002)
    elif bname == "lantern_handle":
        pts = [(-0.058, 0, 0.215), (-0.062, 0, 0.280), (0.0, 0, 0.315), (0.062, 0, 0.280), (0.058, 0, 0.215)]
        _add_tube(bm, pts, [0.0055] * 5, seg=8)


def _build_fishing_rod(bm, bname, p):
    L = float(p.get("length", 2.2))
    spine = [
        (0.0, 0.0, 0.0),
        (0.015 * L, 0.0, 0.25 * L),
        (0.038 * L, 0.0, 0.52 * L),
        (0.082 * L, 0.0, 0.78 * L),
        (0.140 * L, 0.0, L),
    ]
    if bname == "rod_shaft":
        rads = [0.013, 0.010, 0.0075, 0.005, 0.0028]
        _add_tube(bm, spine, rads, seg=10)
    elif bname == "rod_grip":
        _add_lathe(bm, [(0.0, 0.0), (0.020, 0.008), (0.018, 0.15), (0.021, 0.32), (0.0, 0.33)], seg=12)
    elif bname == "rod_reel":
        _add_chamfer_box(bm, (0.0, -0.024, 0.26), (0.022, 0.035, 0.055), bevel=0.004)
        _add_lathe(bm, [(0.0, -0.025), (0.032, -0.025), (0.032, 0.025), (0.0, 0.025)], seg=14, rot_deg=[0, 90, 0], offset=(0, -0.045, 0.26))
    elif bname == "rod_guides":
        for i in range(1, 5):
            pt = spine[i]
            _add_chamfer_box(bm, (pt[0] + 0.010, pt[1], pt[2]), (0.018, 0.014, 0.016), bevel=0.003)


def _build_crate(bm, bname, p):
    s = float(p.get("size", 0.62))
    post = float(p.get("post", 0.055))
    if bname == "crate_planks":
        # Inset recessed planks + corner posts
        _add_chamfer_box(bm, (0, 0, s * 0.5), (s * 0.90, s * 0.90, s * 0.94), bevel=0.005)
        for z_slat in (s * 0.25, s * 0.50, s * 0.75):
            _add_chamfer_box(bm, (0, 0, z_slat), (s * 0.94, s * 0.94, s * 0.16), bevel=0.004)
    elif bname == "crate_frame":
        # Outer 4 corner posts + top/bottom rims + diagonal face bracing
        for sx in (1.0, -1.0):
            for sy in (1.0, -1.0):
                _add_chamfer_box(bm, (sx * (s * 0.5 - post * 0.4), sy * (s * 0.5 - post * 0.4), s * 0.5), (post, post, s), bevel=0.004)
        for rz in (post * 0.5, s - post * 0.5):
            _add_chamfer_box(bm, (0, 0, rz), (s + 0.014, s + 0.014, post * 0.95), bevel=0.004)
        # Diagonal brace on -Y and +Y faces
        diag_len = math.hypot(s - post * 1.4, s - post * 1.4)
        for sy in (-s * 0.47, s * 0.47):
            _add_chamfer_box(bm, (0, sy, s * 0.5), (diag_len, post * 0.65, post * 0.75), bevel=0.003, rot_deg=[0, 45, 0])
        for sx in (-s * 0.47, s * 0.47):
            _add_chamfer_box(bm, (sx, 0, s * 0.5), (post * 0.65, diag_len, post * 0.75), bevel=0.003, rot_deg=[45, 0, 0])


def _build_barrel(bm, bname, p):
    h = float(p.get("height", 0.90))
    r = float(p.get("radius", 0.35))
    if bname == "barrel_staves":
        # Coopered barrel with recessed lid chime & chamfered stave silhouette
        prof = [
            (0.0, 0.045),
            (r * 0.72, 0.045),
            (r * 0.74, 0.0),
            (r * 0.84, 0.0),
            (r * 0.96, h * 0.20),
            (r * 1.00, h * 0.50),
            (r * 0.96, h * 0.80),
            (r * 0.84, h),
            (r * 0.74, h),
            (r * 0.72, h - 0.045),
            (0.0, h - 0.045),
        ]
        _add_lathe(bm, prof, seg=20)
    elif bname == "barrel_hoops":
        for z_f, r_f in ((0.12, 0.92), (0.32, 0.99), (0.68, 0.99), (0.88, 0.92)):
            z = h * z_f
            rr = r * r_f
            _add_lathe(bm, [(rr - 0.006, z - 0.022), (rr + 0.012, z - 0.020), (rr + 0.012, z + 0.020), (rr - 0.006, z + 0.022)], seg=20, close_loop=True)
        _add_chamfer_box(bm, (0, -r * 0.99, h * 0.5), (0.045, 0.035, 0.045), bevel=0.005)


def _build_chair(bm, bname, p):
    sh = float(p.get("seat_h", 0.45))
    sw = float(p.get("seat", 0.44))
    bh = float(p.get("back_h", 0.48))
    if bname == "chair_seat":
        _add_chamfer_box(bm, (0, 0, sh), (sw, sw, 0.045), bevel=0.008)
    elif bname == "chair_frame":
        for sx in (1.0, -1.0):
            for sy in (1.0, -1.0):
                leg_h = (sh + bh) if sy > 0 else (sh - 0.01)
                _add_chamfer_box(bm, (sx * (sw * 0.44), sy * (sw * 0.44), leg_h * 0.5), (0.042, 0.042, leg_h), bevel=0.005)
        # Apron rails + top crest rail + 3 vertical backrest spindles
        _add_chamfer_box(bm, (0, -sw * 0.43, sh - 0.045), (sw * 0.84, 0.025, 0.045), bevel=0.003)
        _add_chamfer_box(bm, (0, sw * 0.44, sh + bh - 0.035), (sw * 0.92, 0.038, 0.068), bevel=0.007)
        for sp_x in (-sw * 0.22, 0.0, sw * 0.22):
            _add_chamfer_box(bm, (sp_x, sw * 0.44, sh + bh * 0.48), (0.028, 0.022, bh * 0.82), bevel=0.004)


def _build_table(bm, bname, p):
    L = float(p.get("length", 1.25))
    W = float(p.get("width", 0.72))
    H = float(p.get("height", 0.76))
    if bname == "table_top":
        _add_chamfer_box(bm, (0, 0, H - 0.024), (L, W, 0.048), bevel=0.008)
    elif bname == "table_frame":
        for sx in (1.0, -1.0):
            for sy in (1.0, -1.0):
                _add_chamfer_box(bm, (sx * (L * 0.43), sy * (W * 0.41), (H - 0.03) * 0.5), (0.062, 0.062, H - 0.03), bevel=0.006)
        _add_chamfer_box(bm, (0, -W * 0.40, H - 0.085), (L * 0.82, 0.028, 0.075), bevel=0.004)
        _add_chamfer_box(bm, (0, W * 0.40, H - 0.085), (L * 0.82, 0.028, 0.075), bevel=0.004)
        _add_chamfer_box(bm, (0, 0, 0.18), (L * 0.82, 0.045, 0.045), bevel=0.005)


def _build_lamp_post(bm, bname, p):
    H = float(p.get("height", 3.0))
    if bname == "lamp_post_pole":
        # Fluted stepped cast-iron plinth + tapered post + decorative scroll bracket
        _add_lathe(bm, [
            (0.0, 0.0), (0.20, 0.0), (0.19, 0.14), (0.14, 0.24),
            (0.11, 0.52), (0.068, 0.58), (0.056, H * 0.65),
            (0.072, H * 0.68), (0.050, H - 0.10), (0.075, H - 0.06), (0.0, H - 0.06),
        ], seg=12)
        # Decorative upper swan-neck scroll crossbar & lantern crown cap
        _add_chamfer_box(bm, (0, 0, H - 0.12), (0.48, 0.042, 0.042), bevel=0.006)
        _add_lathe(bm, [(0.0, H + 0.28), (0.22, H + 0.29), (0.16, H + 0.36), (0.04, H + 0.46), (0.0, H + 0.52)], seg=8)
    elif bname == "lamp_post_glass":
        # Faceted Victorian hex lantern glass globe
        _add_lathe(bm, [(0.0, H - 0.04), (0.11, H - 0.02), (0.18, H + 0.24), (0.15, H + 0.28), (0.0, H + 0.28)], seg=6)


def _build_tree(bm, bname, p):
    th = float(p.get("trunk_h", 1.55))
    cr = float(p.get("crown_r", 1.05))
    if bname == "tree_trunk":
        # Flared root buttresses + curved bifurcated stylized trunk
        _add_tube(bm, [(0, 0, 0.0), (0.02, 0, th * 0.35), (-0.03, 0.02, th * 0.72), (0, 0, th * 1.05)], [0.24, 0.15, 0.12, 0.09], seg=10)
        for i in range(4):
            a = 2.0 * math.pi * i / 4 + 0.4
            _add_tube(bm, [(math.cos(a) * 0.14, math.sin(a) * 0.14, 0.18), (math.cos(a) * 0.32, math.sin(a) * 0.32, 0.0)], [0.095, 0.035], seg=6)
    elif bname == "tree_crown":
        # Multi-lobed sculpted low-poly stylized foliage clusters (clean faceted silhouette)
        clusters = [
            ((0, 0, th + cr * 0.52), (cr * 0.88, cr * 0.88, cr * 0.72)),
            ((cr * 0.42, -cr * 0.28, th + cr * 0.28), (cr * 0.62, cr * 0.60, cr * 0.52)),
            ((-cr * 0.45, cr * 0.22, th + cr * 0.34), (cr * 0.64, cr * 0.62, cr * 0.54)),
            ((0.08, cr * 0.45, th + cr * 0.26), (cr * 0.56, cr * 0.56, cr * 0.48)),
            ((-0.06, -0.05, th + cr * 0.98), (cr * 0.54, cr * 0.54, cr * 0.48)),
        ]
        for pos, rad in clusters:
            _add_sphere(bm, pos, rad, seg=9, rings=6)


def _build_rock(bm, bname, p):
    s = float(p.get("size", 0.85))
    if bname == "rock_boulder":
        # Stylized angular stratified cliff boulder group grounded on Z=0
        stones = [
            ((0.0, 0.0, s * 0.28), (s * 0.55, s * 0.48, s * 0.36), (6, 10, 15)),
            ((s * 0.38, s * 0.14, s * 0.16), (s * 0.32, s * 0.28, s * 0.22), (-14, 18, 42)),
            ((-s * 0.34, -s * 0.18, s * 0.14), (s * 0.28, s * 0.25, s * 0.18), (12, -16, -28)),
        ]
        for pos, rxyz, rot in stones:
            _add_sphere(bm, pos, rxyz, seg=10, rings=7, rot_deg=rot)
        # Subtle deterministic mineral planar facet chiseling without degenerate faces
        for idx, v in enumerate(bm.verts):
            ang = idx * 1.6180339
            if v.co.z < 0.02:
                v.co.z = 0.0
            else:
                v.co.x += math.sin(ang) * 0.028 * s
                v.co.y += math.cos(ang * 1.3) * 0.028 * s
    elif bname == "rock_moss":
        # 3 low-profile organic moss cushions nestled onto upper boulder slopes & crevices
        caps = [
            ((-0.06 * s, 0.05 * s, s * 0.44), (s * 0.24, s * 0.20, s * 0.11), (6, 8, 15)),
            ((s * 0.28, s * 0.10, s * 0.24), (s * 0.16, s * 0.14, s * 0.09), (-12, 16, 40)),
            ((-s * 0.26, -s * 0.13, s * 0.20), (s * 0.15, s * 0.13, s * 0.08), (10, -14, -26)),
        ]
        for pos, rxyz, rot in caps:
            _add_sphere(bm, pos, rxyz, seg=10, rings=6, rot_deg=rot)


def _build_house(bm, bname, p):
    w = float(p.get("width", 4.0))
    d = float(p.get("depth", 3.0))
    wh = float(p.get("wall_h", 2.5))
    rh = float(p.get("roof_h", 1.45))
    if bname == "house_stone":
        # Ashlar stone plinth + entry doorstep + stepped chimney
        _add_chamfer_box(bm, (0, 0, 0.22), (w + 0.18, d + 0.18, 0.44), bevel=0.025)
        _add_chamfer_box(bm, (0, -d * 0.5 - 0.32, 0.10), (1.35, 0.65, 0.20), bevel=0.02)
        _add_chamfer_box(bm, (-w * 0.32, d * 0.26, wh + rh * 0.65), (0.58, 0.58, rh * 1.45), bevel=0.025)
        _add_chamfer_box(bm, (-w * 0.32, d * 0.26, wh + rh * 1.38), (0.72, 0.72, 0.18), bevel=0.02)
    elif bname == "house_walls":
        # Main plaster upper story + overhanging jetty/gable fill
        _add_chamfer_box(bm, (0, 0, 0.44 + (wh - 0.44) * 0.5), (w, d, wh - 0.44), bevel=0.02)
        # Front & back gable triangles tucked cleanly under pitched roof eaves
        gy = d * 0.5 - 0.02
        rings = [
            [(-w * 0.5, -gy, wh), (w * 0.5, -gy, wh), (w * 0.5, gy, wh), (-w * 0.5, gy, wh)],
            [(-0.04, -gy, wh + rh * 0.92), (0.04, -gy, wh + rh * 0.92), (0.04, gy, wh + rh * 0.92), (-0.04, gy, wh + rh * 0.92)],
        ]
        _add_loft_profiles(bm, rings, cap_start=True, cap_end=True)
    elif bname == "house_timber":
        # Tudor half-timber corner posts, belt beam, cross braces, roof ridge beam & porch pillars
        for sx in (1.0, -1.0):
            for sy in (1.0, -1.0):
                _add_chamfer_box(bm, (sx * w * 0.5, sy * d * 0.5, wh * 0.5), (0.16, 0.16, wh), bevel=0.015)
        _add_chamfer_box(bm, (0, 0, 1.35), (w + 0.10, d + 0.10, 0.14), bevel=0.015)
        _add_chamfer_box(bm, (0, 0, wh), (w + 0.14, d + 0.14, 0.16), bevel=0.015)
        _add_chamfer_box(bm, (0, -d * 0.5 - 0.06, 2.08), (1.18, 0.14, 0.14), bevel=0.015)
        _add_chamfer_box(bm, (0, 0, wh + rh + 0.06), (0.20, d + 0.72, 0.18), bevel=0.02)
    elif bname == "house_roof":
        # Thick chamfered pitched roof slabs draping downward (/\) from ridge over eaves
        ov = 0.35
        hw = w * 0.5 + ov
        slope_len = math.hypot(hw, rh)
        ang = math.degrees(math.atan2(rh, hw))
        for sx in (-1.0, 1.0):
            cx = sx * hw * 0.5
            cz = wh + rh * 0.5 + 0.06
            _add_chamfer_box(bm, (cx, 0, cz), (slope_len + 0.12, d + 2 * ov, 0.16), bevel=0.025, rot_deg=[0, sx * ang, 0])
    elif bname == "house_door":
        # Hinged planked oak door anchored near (-0.42, -d/2, Z) for door_leaf bone swing
        _add_chamfer_box(bm, (0.0, -d * 0.5 - 0.02, 1.06), (0.86, 0.08, 1.88), bevel=0.012)
        _add_chamfer_box(bm, (0.0, -d * 0.5 - 0.065, 1.48), (0.78, 0.03, 0.10), bevel=0.008)
        _add_chamfer_box(bm, (0.0, -d * 0.5 - 0.065, 0.62), (0.78, 0.03, 0.10), bevel=0.008)
        _add_sphere(bm, (0.33, -d * 0.5 - 0.09, 0.96), 0.038, seg=10, rings=6)
    elif bname == "house_windows":
        for wx in (-w * 0.30, w * 0.30):
            _add_chamfer_box(bm, (wx, -d * 0.5 - 0.02, 1.62), (0.74, 0.08, 0.76), bevel=0.01)
    elif bname == "house_shutters_L":
        _add_chamfer_box(bm, (w * 0.30 + 0.36, -d * 0.5 - 0.045, 1.62), (0.28, 0.05, 0.74), bevel=0.008)
    elif bname == "house_shutters_R":
        _add_chamfer_box(bm, (-w * 0.30 - 0.36, -d * 0.5 - 0.045, 1.62), (0.28, 0.05, 0.74), bevel=0.008)


# ---------------------------------------------------------------------------
# Dispatcher Entrypoint
# ---------------------------------------------------------------------------

_DISPATCH = {
    "sword_": _build_sword,
    "shield_": _build_shield,
    "axe_": _build_axe,
    "wh_": _build_war_hammer,
    "war_hammer_": _build_war_hammer,
    "mace_": _build_mace,
    "spear_": _build_spear,
    "dagger_": _build_dagger,
    "bow_": _build_bow,
    "crossbow_": _build_crossbow,
    "staff_": _build_staff,
    "pistol_": _build_flintlock,
    "blaster_": _build_blaster,
    "hammer_": _build_hammer,
    "pickaxe_": _build_pickaxe,
    "shovel_": _build_shovel,
    "wrench_": _build_wrench,
    "saw_": _build_saw,
    "torch_": _build_torch,
    "lantern_": _build_lantern,
    "rod_": _build_fishing_rod,
    "crate_": _build_crate,
    "barrel_": _build_barrel,
    "chair_": _build_chair,
    "table_": _build_table,
    "lamp_post_": _build_lamp_post,
    "tree_": _build_tree,
    "rock_": _build_rock,
    "house_": _build_house,
}


def build_procedural_part(bm, part):
    """Build any weapon, tool, prop, nature, or architecture procedural mesh part."""
    bname = str(part.get("builder", ""))
    params = part.get("builder_params") or {}
    for pfx, fn in _DISPATCH.items():
        if bname.startswith(pfx):
            fn(bm, bname, params)
            bmesh, _, _, _ = _bm_tools()
            bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
            return
    raise ValueError(f"Unknown weapon/prop procedural builder: {bname!r}")
