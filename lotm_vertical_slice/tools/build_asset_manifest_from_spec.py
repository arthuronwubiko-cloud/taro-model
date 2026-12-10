#!/usr/bin/env python3
"""Generate tools/asset_3d_manifest.json from the master specification tables."""

import json
import os
import re

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SPEC_PATH = "/Users/mac/Downloads/master_3d_asset_copilot_specification.md"
OUTPUT_PATH = os.path.join(ROOT, "tools", "asset_3d_manifest.json")

SPECIES_SOURCE_NAMES = [
    "Mossback_Strider", "Glimmer_Stag", "Thorn_Raptor", "Canopy_Stalker",
    "Emerald_Mantis", "Forest_Wyrm", "Dune_Carapace", "Sunscale_Scorpion",
    "Sandstorm_Scarab", "Mirage_Serpent", "Solar_Basilisk", "Frost_Direwolf",
    "Glacial_Mammoth", "Rime_Drake", "Cryo_Wraith", "Permafrost_Beetle",
    "Alley_Gargoyle", "Clockwork_Stalker", "Steam_Sentinel", "Oni_Hanpon",
    "Oni_Tennen_Suit", "Ash_Wyvern", "Magma_Golem", "Cinder_Moth",
    "Obsidian_Oni", "Alpha_Taros_Rex", "Tide_Snapper", "Sea_Serpent",
    "Reef_Leviathan", "Abyssal_Kraken",
]

ARMOR_SOURCE_NAMES = [
    "Leather Trenchcoat", "Ironspire Watch Coat", "Chainmail Hauberk",
    "Whisperwoods Ranger Garb", "Sunscorch Desert Mail", "Frostpeak Fur-Plate",
    "Tinkertown Brass Exo-Plate", "Mermen Abyssal Scale-Mail",
    "Sanguine Crimson Vestments", "Steel Knight Cuirass", "Oni Hanpon War-Armor",
    "Oni Tennen Spirit-Suit", "Dragonsteel Sovereign Plate", "Astral Archon Regalia",
]

WEAPON_SOURCE_NAMES = [
    "Iron Shortsword", "Longsword", "Katana", "Saber", "Rapier", "Greatsword",
    "Claymore", "Dagger", "Parrying Dagger", "Battleaxe", "Halberd", "Pike",
    "Lance", "Warhammer", "Flanged Mace", "Morningstar", "Quarterstaff",
    "Glaive", "Scythe", "Kukri", "Machete", "Nguni Assegai Spear",
    "Yoruba Ida Sword", "Segmented Whip-Sword", "Twin Hook-Swords",
    "Meteor Hammer", "Flintlock Pistol", "Six-Chamber Revolver",
    "Silver-Lined Revolver", "Coach Shotgun", "Lever Carbine",
    "Bolt-Action Rifle", "Spirit-Scope Marksman", "Clockwork SMG",
    "Gatling Crank Gun", "Steam Blunderbuss", "Shortbow", "Longbow",
    "Hand Crossbow", "Siege Arbalest", "Grappling Crossbow", "Spirit Wand",
    "Runic Staff", "Crystal Focus Orb", "Sun-Emblem Scepter",
    "Dragonsteel Astral Blade", "Iron Knuckle Gauntlets",
    "Brass Steam-Fist Gauntlets", "Dragonscale Cestus Gauntlets",
    "Obsidian Oni-Brawler Gauntlets", "Steel Tiger Claws",
    "Raptor-Talon Fighting Claws", "Mermen Coral-Fang Claws",
    "Astral Shadow-Reaper Claws",
]


def table_rows(markdown, heading):
    start = markdown.index(heading)
    section = markdown[start:]
    lines = section.splitlines()
    rows = []
    for line in lines:
        if not line.startswith("| `"):
            if rows:
                break
            continue
        cells = [cell.strip() for cell in line.strip().strip("|").split("|")]
        rows.append(cells)
    return rows


def clean(value):
    return value.replace("**", "").replace("`", "").strip()

def int_value(value):
    return int(clean(value).replace(",", ""))


def hex_value(value):
    match = re.search(r"#[0-9A-Fa-f]{6}", value)
    return match.group(0).upper() if match else "#FFFFFF"


def tuple_dimensions(value):
    values = [float(item) for item in re.findall(r"\d+(?:\.\d+)?", value)]
    return "(%s)" % ", ".join(str(item) for item in values)


def profile_for_mob(archetype, primary):
    if archetype == "serpent" and primary in {"#146B8F", "#0F4D75"}:
        return "abyssal_biolum_scales"
    if archetype == "oni":
        return "oni_obsidian_lacquer"
    return "FORGED_STEEL_BLADE"


def weapon_dimensions(name, length):
    lower = name.lower()
    if "dagger" in lower or "duster" in lower or "gauntlet" in lower or "bracer" in lower:
        return "(0.16, 0.16, %.2f)" % length
    if "pistol" in lower or "revolver" in lower:
        return "(0.18, 0.18, %.2f)" % length
    if "bow" in lower or "crossbow" in lower or "ballista" in lower:
        return "(0.16, 0.20, %.2f)" % length
    if "staff" in lower or "spear" in lower or "pike" in lower or "halberd" in lower or "glaive" in lower:
        return "(0.12, 0.12, %.2f)" % length
    return "(0.16, 0.16, %.2f)" % length


def build_assets(markdown):
    assets = {}

    mob_rows = table_rows(markdown, "### Complete 30-Species Specification Table")
    for index, row in enumerate(mob_rows):
        asset_id = clean(row[0])
        bounds = tuple_dimensions(row[5])
        rough, metallic, eye_energy = [float(clean(item)) for item in row[10].split("/")]
        mechanic_socket = clean(row[11])
        mechanic, socket = mechanic_socket.rsplit("(", 1)
        socket = socket.rstrip(")")
        primary = hex_value(row[7])
        archetype = clean(row[4])
        assets[asset_id] = {
            "id": asset_id,
            "category": "mobs",
            "name": clean(row[1]),
            "source_name": SPECIES_SOURCE_NAMES[index],
            "source_index": index,
            "species_name": SPECIES_SOURCE_NAMES[index],
            "biome": clean(row[2]),
            "class": clean(row[3]),
            "rig_archetype": archetype,
            "bounds_m": bounds,
            "dimensions_m": bounds,
            "lod0_tris": int_value(row[6]),
            "primary_hex": primary,
            "accent_hex": hex_value(row[8]),
            "eye_hex": hex_value(row[9]),
            "roughness": rough,
            "metallic": metallic,
            "eye_emission_energy": eye_energy,
            "signature_mechanic": mechanic.strip(),
            "vfx_socket_name": socket.strip(),
            "material_profile": profile_for_mob(archetype, primary),
            "glb_path": "res://assets/models/mobs/%s.glb" % asset_id,
        }

    armor_rows = table_rows(markdown, "| `arm_01`")
    for index, row in enumerate(armor_rows):
        asset_id = clean(row[0])
        category = "armor" if asset_id.startswith("arm_") else "attire"
        is_armor = category == "armor"
        assets[asset_id] = {
            "id": asset_id,
            "category": category,
            "name": clean(row[1]),
            "source_name": clean(row[1]) if category == "attire" else ARMOR_SOURCE_NAMES[index],
            "source_index": index - 14 if category == "attire" else index,
            "subcategory": clean(row[2]),
            "submesh_slots": ["Headgear", "Chest", "Gloves", "Legs", "Boots"],
            "lod0_tris": int_value(row[4]),
            "material_profile": clean(row[5]),
            "primary_hex": hex_value(row[6]),
            "secondary_hex": hex_value(row[7]),
            "trim_hex": hex_value(row[8]),
            "metallic": float(clean(row[9])),
            "roughness": float(clean(row[10])),
            "dimensions_m": "(1.02, 1.80, 0.46)" if not is_armor else "(1.08, 1.82, 0.48)",
            "collision_suffix": "-convcolonly",
            "glb_path": "res://assets/models/%s/%s.glb" % (category, asset_id),
        }

    weapon_rows = table_rows(markdown, "| `wpn_01`")
    weapon_index = 0
    for row in weapon_rows:
        asset_id = clean(row[0])
        if asset_id.startswith("ammo_"):
            category = "ammo"
            output_dir = "weapons"
        elif asset_id.startswith("hook_"):
            category = "hooks"
            output_dir = "hooks"
        else:
            category = "weapons"
            output_dir = "weapons"
        length = float(clean(row[4]))
        socket = clean(row[7])
        assets[asset_id] = {
            "id": asset_id,
            "category": category,
            "name": clean(row[1]),
            "source_name": WEAPON_SOURCE_NAMES[weapon_index] if category == "weapons" else clean(row[1]),
            "source_index": weapon_index if category == "weapons" else -1,
            "weapon_class": clean(row[2]),
            "material_profile": clean(row[3]),
            "length_m": length,
            "dimensions_m": weapon_dimensions(clean(row[1]), length),
            "lod0_tris": int_value(row[5]),
            "attach_bone": clean(row[6]),
            "socket_marker": socket,
            "accent_hex": hex_value(row[8]),
            "primary_hex": "#A8B3BF" if clean(row[3]) == "FORGED_STEEL_BLADE" else "#474D57" if clean(row[3]) == "GUNMETAL_AND_WALNUT" else "#D6AD42" if clean(row[3]) == "ARCANE_CRYSTAL_AND_GOLD" else "#754F30",
            "metallic": 0.92 if clean(row[3]) == "FORGED_STEEL_BLADE" else 0.85 if clean(row[3]) == "GUNMETAL_AND_WALNUT" else 0.78 if clean(row[3]) == "ARCANE_CRYSTAL_AND_GOLD" else 0.04,
            "roughness": 0.28 if clean(row[3]) == "FORGED_STEEL_BLADE" else 0.36 if clean(row[3]) == "GUNMETAL_AND_WALNUT" else 0.22 if clean(row[3]) == "ARCANE_CRYSTAL_AND_GOLD" else 0.76,
            "collision_suffix": "-col",
            "glb_path": "res://assets/models/%s/%s.glb" % (output_dir, asset_id),
        }
        if category == "weapons":
            weapon_index += 1

    for row in table_rows(markdown, "| `itm_01`"):
        asset_id = clean(row[0])
        category = "items" if asset_id.startswith("itm_") else ("vehicles" if asset_id in {"prop_06", "prop_07"} else "stations")
        output_dir = "items" if asset_id.startswith("itm_") else ("vehicles" if category == "vehicles" else "stations")
        assets[asset_id] = {
            "id": asset_id,
            "category": category,
            "name": clean(row[1]),
            "source_name": clean(row[1]),
            "subcategory": clean(row[2]),
            "bounds_m": tuple_dimensions(row[3]),
            "dimensions_m": tuple_dimensions(row[3]),
            "lod0_tris": int_value(row[4]),
            "shader_architecture": clean(row[5]),
            "collision_suffix": clean(row[6]),
            "is_refractive_glass": asset_id.startswith("itm_") and int(asset_id.split("_")[1]) <= 10,
            "primary_hex": "#C8A75A",
            "emission_hex": hex_value(row[7]),
            "emission_energy": float(clean(row[8])),
            "metallic": 0.10,
            "roughness": 0.28,
            "glb_path": "res://assets/models/%s/%s.glb" % (output_dir, asset_id),
        }

    expected = {
        "mobs": 30,
        "armor": 14,
        "attire": 8,
        "weapons": 54,
        "ammo": 2,
        "hooks": 5,
        "items": 24,
        "stations": 6,
        "vehicles": 2,
    }
    counts = {key: 0 for key in expected}
    for spec in assets.values():
        counts[spec["category"]] += 1
    if counts != expected:
        raise ValueError("Unexpected asset counts: %s" % counts)

    manifest = {
        "asset_count": len(assets),
        "schema_version": 2,
        "assets": dict(sorted(assets.items())),
    }
    os.makedirs(os.path.dirname(OUTPUT_PATH), exist_ok=True)
    with open(OUTPUT_PATH, "w", encoding="utf-8") as output:
        json.dump(manifest, output, indent="\t", ensure_ascii=False)
        output.write("\n")
    print("Wrote %d assets to %s" % (len(assets), OUTPUT_PATH))


def main():
    with open(SPEC_PATH, "r", encoding="utf-8") as spec_file:
        build_assets(spec_file.read())


if __name__ == "__main__":
    main()
