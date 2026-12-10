#!/usr/bin/env python3
"""Generate every 3D asset in the Taros manifest with Blender 4.x.

Run from lotm_vertical_slice:
    blender --background --python tools/generate_all_3d_glb_assets.py
"""

import json
import math
import os
import sys

try:
    import bpy
    import bmesh
    from mathutils import Vector
except ImportError as exc:
    raise SystemExit("Run this script with Blender 4.x: %s" % exc)


ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
MANIFEST_PATH = os.path.join(ROOT, "tools", "asset_3d_manifest.json")
OUTPUT_ROOT = os.path.join(ROOT, "assets", "models")
ASSET_CATEGORY_DIRS = {
    "mobs": "mobs",
    "armor": "armor",
    "attire": "attire",
    "weapons": "weapons",
    "ammo": "weapons",
    "hooks": "hooks",
    "items": "items",
    "stations": "stations",
    "vehicles": "vehicles",
}


def parse_dimensions(value):
    if isinstance(value, (list, tuple)):
        return tuple(float(part) for part in value)
    cleaned = str(value).strip().strip("()")
    return tuple(float(part.strip()) for part in cleaned.split(","))


def hex_rgba(value, alpha=1.0):
    value = str(value).lstrip("#")
    if len(value) != 6:
        raise ValueError("Expected 6-digit hex color: %s" % value)
    return tuple(int(value[i:i + 2], 16) / 255.0 for i in (0, 2, 4)) + (alpha,)


def reset_scene():
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.object.delete(use_global=False)
    for datablocks in (
        bpy.data.meshes,
        bpy.data.curves,
        bpy.data.armatures,
        bpy.data.actions,
        bpy.data.materials,
        bpy.data.cameras,
        bpy.data.lights,
    ):
        for datablock in list(datablocks):
            if datablock.users == 0:
                datablocks.remove(datablock)


def make_material(name, spec, role="primary"):
    material = bpy.data.materials.new(name=name)
    material.use_nodes = True
    material.diffuse_color = hex_rgba(spec.get("%s_hex" % role, spec.get("primary_hex", "#FFFFFF")))
    nodes = material.node_tree.nodes
    principled = nodes.get("Principled BSDF")
    principled.inputs["Base Color"].default_value = hex_rgba(
        spec.get("%s_hex" % role, spec.get("primary_hex", "#FFFFFF"))
    )
    principled.inputs["Metallic"].default_value = float(spec.get("metallic", 0.0))
    principled.inputs["Roughness"].default_value = float(spec.get("roughness", 0.5))
    emission_hex = spec.get("emission_hex", spec.get("eye_hex", "#000000"))
    emission_energy = float(spec.get("emission_energy", spec.get("eye_emission_energy", 0.0)))
    if emission_energy > 0.0:
        principled.inputs["Emission Color"].default_value = hex_rgba(emission_hex)
        principled.inputs["Emission Strength"].default_value = emission_energy
    material.blend_method = "BLEND" if spec.get("is_refractive_glass", False) else "OPAQUE"
    material.use_screen_refraction = spec.get("is_refractive_glass", False)
    material.show_transparent_back = not spec.get("is_refractive_glass", False)
    material.use_backface_culling = not spec.get("is_refractive_glass", False)
    material["godot_normal_texture"] = "res://assets/textures/%s_normal.png" % str(spec.get("material_profile", "generic")).lower()
    material["godot_orm_texture"] = "res://assets/textures/%s_orm.png" % str(spec.get("material_profile", "generic")).lower()
    return material


def add_bevel(obj, width=0.035, segments=2):
    modifier = obj.modifiers.new(name="Bevel", type="BEVEL")
    modifier.width = width
    modifier.segments = segments
    modifier.affect = "EDGES"
    modifier.limit_method = "ANGLE"
    modifier.angle_limit = math.radians(30.0)
    return modifier


def add_cube(name, location, scale, material, bevel=0.035):
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=location)
    obj = bpy.context.object
    obj.name = name
    obj.dimensions = scale
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    if material:
        obj.data.materials.append(material)
    add_bevel(obj, bevel)
    return obj


def add_cylinder(name, location, radius, depth, material, vertices=16, rotation=(0.0, 0.0, 0.0)):
    bpy.ops.mesh.primitive_cylinder_add(vertices=vertices, radius=radius, depth=depth, location=location, rotation=rotation)
    obj = bpy.context.object
    obj.name = name
    if material:
        obj.data.materials.append(material)
    add_bevel(obj, min(0.025, radius * 0.18))
    return obj


def add_uv_sphere(name, location, scale, material, segments=16, rings=8):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=segments, ring_count=rings, location=location)
    obj = bpy.context.object
    obj.name = name
    obj.scale = scale
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    if material:
        obj.data.materials.append(material)
    return obj


def add_empty(name, location, parent=None):
    bpy.ops.object.empty_add(type="PLAIN_AXES", location=location)
    obj = bpy.context.object
    obj.name = name
    obj.empty_display_size = 0.06
    if parent:
        obj.parent = parent
    return obj


def make_armature(name, bone_names):
    bpy.ops.object.armature_add(enter_editmode=True)
    armature = bpy.context.object
    armature.name = name
    armature.data.name = name + "_Rig"
    edit_bones = armature.data.edit_bones
    root = edit_bones[0]
    root.name = bone_names[0]
    root.head = (0.0, 0.0, 0.0)
    root.tail = (0.0, 0.0, 0.18)
    for index, bone_name in enumerate(bone_names[1:], start=1):
        bone = edit_bones.new(bone_name)
        bone.head = (0.0, 0.0, 0.15 + index * 0.015)
        bone.tail = (0.0, 0.0, 0.20 + index * 0.015)
        bone.parent = root
    bpy.ops.object.mode_set(mode="OBJECT")
    return armature


def create_humanoid_rig():
    bones = ["Root", "Pelvis", "Spine_Lower", "Spine_Middle", "Spine_Upper", "Chest", "Neck", "Head", "Jaw"]
    for side in ("L", "R"):
        bones.extend(["Clavicle_%s" % side, "UpperArm_%s" % side, "Forearm_%s" % side, "Hand_%s" % side, "Thumb_%s" % side])
        bones.extend(["Thigh_%s" % side, "Shin_%s" % side, "Foot_%s" % side, "Toe_%s" % side])
    bones.extend(["Hem_Front", "Hem_Back", "Hem_L", "Hem_R", "Robe_Front", "Robe_Back"])
    bones.extend(["Weapon_R", "Weapon_L", "Headgear", "Chest_Armor", "Glove_L", "Glove_R"])
    while len(bones) < 52:
        bones.append("Aux_%02d" % len(bones))
    return make_armature("Humanoid_52Bone_Rig", bones)


def create_creature_rig(archetype):
    skeletons = {
        "quadruped": ["Root", "Pelvis", "Spine_01", "Spine_02", "Spine_03", "Neck", "Head", "Jaw", "Leg_FL_01", "Leg_FL_02", "Leg_FL_03", "Leg_FR_01", "Leg_FR_02", "Leg_FR_03", "Leg_BL_01", "Leg_BL_02", "Leg_BL_03", "Leg_BR_01", "Leg_BR_02", "Leg_BR_03", "Tail_01", "Tail_02"],
        "raptor": ["Root", "Pelvis", "Spine_01", "Spine_02", "Spine_03", "Neck", "Head", "Jaw", "Leg_L_01", "Leg_L_02", "Leg_L_03", "Foot_L", "Leg_R_01", "Leg_R_02", "Leg_R_03", "Foot_R", "Tail_01", "Tail_02", "Tail_03", "Claw_R"],
        "arachnid": ["Root", "Thorax", "Abdomen", "Head", "Mandible_L", "Mandible_R", "Claw_L", "Claw_R", "Leg_L1_01", "Leg_L1_02", "Leg_L2_01", "Leg_L2_02", "Leg_L3_01", "Leg_L3_02", "Leg_L4_01", "Leg_L4_02", "Leg_R1_01", "Leg_R1_02", "Leg_R2_01", "Leg_R2_02", "Leg_R3_01", "Leg_R3_02", "Leg_R4_01", "Leg_R4_02", "Stinger_01", "Stinger_02"],
        "wyvern": ["Root", "Pelvis", "Spine_01", "Spine_02", "Spine_03", "Spine_04", "Neck_01", "Neck_02", "Head", "Jaw", "Wing_L_01", "Wing_L_02", "Wing_L_03", "Wing_L_04", "Wing_R_01", "Wing_R_02", "Wing_R_03", "Wing_R_04", "Leg_L_01", "Leg_L_02", "Leg_L_03", "Leg_R_01", "Leg_R_02", "Leg_R_03", "Tail_01", "Tail_02", "Tail_03", "VFX_Origin"],
        "serpent": ["Root", "Spine_01", "Spine_02", "Spine_03", "Spine_04", "Spine_05", "Spine_06", "Spine_07", "Spine_08", "Spine_09", "Spine_10", "Spine_11", "Spine_12", "Spine_13", "Spine_14", "Neck", "Head", "Jaw"],
        "titan": ["Root", "Pelvis", "Spine_01", "Spine_02", "Spine_03", "Chest", "Neck", "Head", "Jaw", "Arm_L_01", "Arm_L_02", "Arm_L_03", "Hand_L", "Arm_R_01", "Arm_R_02", "Arm_R_03", "Hand_R", "Leg_L_01", "Leg_L_02", "Leg_L_03", "Foot_L", "Leg_R_01", "Leg_R_02", "Leg_R_03", "Foot_R", "Ground_IK"],
        "oni": ["Root", "Pelvis", "Spine_01", "Spine_02", "Spine_03", "Chest", "Neck", "Head", "Jaw", "Clavicle_L", "UpperArm_L", "Forearm_L", "Hand_L", "Clavicle_R", "UpperArm_R", "Forearm_R", "Hand_R", "Thigh_L", "Shin_L", "Foot_L", "Thigh_R", "Shin_R", "Foot_R", "Horn_L", "Horn_R", "Tasset_L", "Tasset_R", "Weapon_L", "Weapon_R", "VFX_Origin", "Cape_01", "Cape_02"],
        "golem": ["Root", "Pelvis", "Spine_01", "Spine_02", "Chest", "Gear_Chest", "Neck", "Head", "Arm_L_01", "Arm_L_02", "Hand_L", "Arm_R_01", "Arm_R_02", "Hand_R", "Leg_L_01", "Leg_L_02", "Foot_L", "Leg_R_01", "Leg_R_02", "Foot_R", "Shoulder_Gear_L", "Shoulder_Gear_R", "Chest_Gear", "VFX_Origin"],
        "alpha_rex": ["Root", "Pelvis", "Spine_01", "Spine_02", "Spine_03", "Spine_04", "Chest", "Neck_01", "Neck_02", "Head", "Jaw", "Leg_L_01", "Leg_L_02", "Leg_L_03", "Foot_L", "Toe_L", "Leg_R_01", "Leg_R_02", "Leg_R_03", "Foot_R", "Toe_R", "Tail_01", "Tail_02", "Tail_03", "Tail_04", "Crown_01", "Crown_02", "Crown_03", "Crown_04", "Maw_Socket", "Foot_L_Socket", "Foot_R_Socket", "VFX_Origin", "Ground_IK"],
    }
    return make_armature("%s_Rig" % archetype.title(), skeletons.get(archetype, skeletons["quadruped"]))


def apply_lod_budget(spec):
    mesh_objects = [obj for obj in bpy.context.scene.objects if obj.type == "MESH"]
    for obj in mesh_objects:
        for modifier in list(obj.modifiers):
            bpy.context.view_layer.objects.active = obj
            obj.select_set(True)
            bpy.ops.object.modifier_apply(modifier=modifier.name)
            obj.select_set(False)
    total_triangles = sum(len(obj.data.polygons) for obj in mesh_objects)
    budget = int(spec.get("lod0_tris", 1000))
    if total_triangles <= budget:
        return
    ratio = max(0.05, float(budget) / float(total_triangles))
    for obj in mesh_objects:
        modifier = obj.modifiers.new(name="LOD0_Decimate", type="DECIMATE")
        modifier.ratio = ratio
        modifier.use_collapse_triangulate = True
        bpy.context.view_layer.objects.active = obj
        obj.select_set(True)
        bpy.ops.object.modifier_apply(modifier=modifier.name)
        obj.select_set(False)


def create_action(armature, name, amplitude, frames=24):
    armature.animation_data_create()
    action = bpy.data.actions.new(name=name)
    armature.animation_data.action = action
    for frame in range(1, frames + 1):
        phase = (frame - 1) / float(frames)
        for bone in armature.pose.bones:
            bone.rotation_euler[0] = math.sin(phase * math.tau) * amplitude
            bone.rotation_euler[1] = math.cos(phase * math.tau) * amplitude * 0.35
            bone.keyframe_insert(data_path="rotation_euler", frame=frame)
    action.use_fake_user = True
    armature.animation_data.action = None
    return action


def stash_actions(armature):
    armature.animation_data_create()
    for name, amplitude in (("Idle_loop", 0.025), ("Walk_loop", 0.12), ("Attack_01", 0.28)):
        action = create_action(armature, name, amplitude)
        track = armature.animation_data.nla_tracks.new()
        track.name = name
        strip = track.strips.new(name, int(action.frame_range[0]), action)
        strip.name = name
        strip.action_frame_start = action.frame_range[0]
        strip.action_frame_end = action.frame_range[1]
        strip.repeat = 1.0
        strip.extrapolation = "NOTHING"
    armature.animation_data.action = None


def bind_mesh_to_armature(mesh, armature):
    modifier = mesh.modifiers.new(name="Armature", type="ARMATURE")
    modifier.object = armature
    modifier.use_deform_preserve_volume = True
    vertex_group = mesh.vertex_groups.new(name=armature.data.bones[0].name)
    for vertex in mesh.data.vertices:
        vertex_group.add([vertex.index], 1.0, "REPLACE")


def build_mob(spec):
    dimensions = parse_dimensions(spec["dimensions_m"])
    primary = make_material(spec["id"] + "_Primary", spec, "primary")
    accent = make_material(spec["id"] + "_Accent", spec, "accent")
    eye = make_material(spec["id"] + "_Eye", spec, "eye")
    body = add_cube("Body", (0.0, dimensions[1] * 0.48, 0.0), (dimensions[0] * 0.58, dimensions[1] * 0.48, dimensions[2] * 0.58), primary, 0.08)
    head = add_cube("Head", (0.0, dimensions[1] * 0.82, -dimensions[2] * 0.28), (dimensions[0] * 0.36, dimensions[1] * 0.24, dimensions[2] * 0.30), accent, 0.07)
    for side in (-1.0, 1.0):
        add_uv_sphere("Eye_%s" % side, (side * dimensions[0] * 0.10, dimensions[1] * 0.86, -dimensions[2] * 0.44), (0.045, 0.045, 0.025), eye, 12, 6)
    archetype = spec["rig_archetype"]
    if archetype in ("quadruped", "raptor", "alpha_rex"):
        for side in (-1.0, 1.0):
            for z in (-0.28, 0.28):
                add_cylinder("Leg_%s_%s" % (side, z), (side * dimensions[0] * 0.22, dimensions[1] * 0.20, dimensions[2] * z), dimensions[0] * 0.07, dimensions[1] * 0.40, primary, 12)
    elif archetype == "arachnid":
        for index in range(6):
            side = -1.0 if index < 3 else 1.0
            add_cylinder("Leg_%d" % index, (side * dimensions[0] * 0.32, dimensions[1] * 0.35, (index % 3 - 1) * dimensions[2] * 0.18), dimensions[0] * 0.055, dimensions[2] * 0.42, accent, 10, (0.0, 0.0, math.radians(70.0)))
    elif archetype in ("wyvern", "serpent"):
        for side in (-1.0, 1.0):
            add_cube("Wing_%s" % side, (side * dimensions[0] * 0.34, dimensions[1] * 0.58, 0.0), (dimensions[0] * 0.55, dimensions[1] * 0.06, dimensions[2] * 0.30), accent, 0.03)
    else:
        for side in (-1.0, 1.0):
            add_cylinder("Arm_%s" % side, (side * dimensions[0] * 0.36, dimensions[1] * 0.50, 0.0), dimensions[0] * 0.08, dimensions[1] * 0.48, primary, 12)
            add_cylinder("Leg_%s" % side, (side * dimensions[0] * 0.18, dimensions[1] * 0.17, 0.0), dimensions[0] * 0.10, dimensions[1] * 0.36, primary, 12)
    armature = create_creature_rig(archetype)
    for obj in (body, head):
        bind_mesh_to_armature(obj, armature)
    stash_actions(armature)
    add_empty(spec["vfx_socket_name"], (0.0, dimensions[1] * 0.55, 0.0), armature)
    return armature


def build_humanoid(spec):
    dimensions = parse_dimensions(spec["dimensions_m"])
    primary = make_material(spec["id"] + "_Primary", spec, "primary")
    secondary = make_material(spec["id"] + "_Secondary", spec, "secondary")
    trim = make_material(spec["id"] + "_Trim", spec, "trim")
    armature = create_humanoid_rig()
    add_cube("Torso", (0.0, 1.10, 0.0), (0.58, 0.62, 0.30), primary, 0.045)
    add_cube("Shoulders", (0.0, 1.42, 0.0), (0.78, 0.20, 0.34), secondary, 0.045)
    for side in (-1.0, 1.0):
        add_cube("Arm_%s" % side, (side * 0.42, 1.10, 0.0), (0.18, 0.62, 0.20), primary, 0.035)
        add_cube("Leg_%s" % side, (side * 0.18, 0.47, 0.0), (0.22, 0.80, 0.24), secondary, 0.04)
        add_cube("Foot_%s" % side, (side * 0.18, 0.10, -0.08), (0.26, 0.16, 0.38), trim, 0.025)
    add_cube("Trim_Belt", (0.0, 0.92, -0.02), (0.64, 0.10, 0.34), trim, 0.018)
    stash_actions(armature)
    return armature


def build_weapon(spec):
    dimensions = parse_dimensions(spec["dimensions_m"])
    primary = make_material(spec["id"] + "_Primary", spec, "primary")
    accent = make_material(spec["id"] + "_Accent", spec, "accent")
    category = spec["category"]
    length = float(spec.get("length_m", dimensions[2]))
    if category in ("ammo", "hooks"):
        add_cylinder("Handle", (0.0, 0.0, 0.0), dimensions[0] * 0.30, length, primary, 12)
        add_cube("Hook", (0.0, 0.0, -length * 0.45), (dimensions[0], dimensions[1], dimensions[2] * 0.48), accent, 0.025)
    elif spec["name"] in ("Gatling Crank Gun",):
        add_cube("Receiver", (0.0, 0.0, 0.0), (dimensions[0], dimensions[1], length * 0.62), primary, 0.035)
        for index in range(6):
            angle = index * math.tau / 6.0
            add_cylinder("Barrel_%d" % index, (math.cos(angle) * 0.10, math.sin(angle) * 0.10, -length * 0.42), 0.025, length * 0.55, accent, 10, (math.pi / 2.0, 0.0, 0.0))
    elif spec["name"] in ("Six-Chamber Revolver", "Silver-Lined Revolver", "Flintlock Pistol"):
        add_cube("Frame", (0.0, 0.0, 0.0), (dimensions[0], dimensions[1], length * 0.48), primary, 0.025)
        add_cylinder("Cylinder", (0.0, 0.0, -length * 0.10), dimensions[0] * 0.42, dimensions[1] * 0.55, accent, 12, (math.pi / 2.0, 0.0, 0.0))
    elif spec["name"] in ("Shortbow", "Longbow", "Hand Crossbow", "Siege Arbalest", "Grappling Crossbow"):
        add_cube("Stock", (0.0, 0.0, 0.0), (dimensions[0], dimensions[1], length), primary, 0.028)
        add_cylinder("String", (0.0, dimensions[1] * 0.55, -length * 0.20), 0.012, length * 0.70, accent, 8)
    elif spec["name"] in ("Spirit Wand", "Runic Staff", "Crystal Focus Orb", "Sun-Emblem Scepter", "Dragonsteel Astral Blade"):
        add_cylinder("Shaft", (0.0, 0.0, 0.0), dimensions[0] * 0.28, length, primary, 12)
        add_uv_sphere("Focus", (0.0, 0.0, -length * 0.52), (dimensions[0] * 0.65, dimensions[1] * 0.65, dimensions[2] * 0.35), accent, 16, 8)
    else:
        add_cylinder("Grip", (0.0, 0.0, length * 0.22), dimensions[0] * 0.30, length * 0.28, accent, 12)
        add_cube("Blade", (0.0, 0.0, -length * 0.22), (dimensions[0], dimensions[1], length * 0.72), primary, 0.018)
        add_cube("Fuller", (0.0, dimensions[1] * 0.52, -length * 0.22), (dimensions[0] * 0.16, 0.012, length * 0.58), accent, 0.008)
        add_cube("Guard", (0.0, 0.0, length * 0.08), (dimensions[0] * 2.2, dimensions[1], dimensions[2] * 0.16), accent, 0.018)
    add_weapon_sockets(spec, length)


def add_weapon_sockets(spec, length):
    asset_id = spec["id"]
    category = spec["category"]
    if category == "hooks":
        add_empty("Tether_Origin_Socket", (0.0, 0.0, length * 0.20))
        add_empty("Claw_Tip_Socket", (0.0, 0.0, -length * 0.54))
        return
    if asset_id == "ammo_01":
        add_empty("Quiver_Top", (0.0, 0.0, length * 0.45))
        return
    if asset_id == "ammo_02":
        add_empty("Tip_Socket", (0.0, 0.0, -length * 0.54))
        return
    numeric_id = int(asset_id.split("_")[1])
    if 1 <= numeric_id <= 31:
        add_empty("Base_Edge_Socket", (0.0, 0.0, length * 0.08))
        add_empty("Tip_Socket", (0.0, 0.0, -length * 0.54))
    elif 32 <= numeric_id <= 41 or 47 <= numeric_id <= 54:
        add_empty("Muzzle_Socket", (0.0, 0.0, -length * 0.54))
        if numeric_id in (35, 36, 37, 38, 39, 40, 41, 48, 49, 50, 52, 53, 54):
            add_empty("Offhand_Grip_Socket", (0.0, 0.0, length * 0.12))
    elif 42 <= numeric_id <= 46:
        add_empty("Catalyst_Core_Socket", (0.0, 0.0, -length * 0.24))


def build_item(spec):
    dimensions = parse_dimensions(spec["dimensions_m"])
    primary = make_material(spec["id"] + "_Primary", spec, "primary")
    if spec["is_refractive_glass"]:
        glass_spec = spec.copy()
        glass_spec["primary_hex"] = "#E0F0FF"
        glass_spec["roughness"] = 0.08
        glass_spec["metallic"] = 0.10
        glass_spec["is_refractive_glass"] = True
        glass = make_material(spec["id"] + "_Outer_Glass", glass_spec, "primary")
        liquid_spec = spec.copy()
        liquid_spec["primary_hex"] = spec["emission_hex"]
        liquid_spec["emission_hex"] = spec["emission_hex"]
        liquid_spec["emission_energy"] = spec["emission_energy"]
        liquid_spec["is_refractive_glass"] = False
        liquid = make_material(spec["id"] + "_Inner_Liquid", liquid_spec, "primary")
        add_cylinder("Outer_Glass", (0.0, 0.0, 0.0), dimensions[0] * 0.46, dimensions[1], glass, 24)
        add_cylinder("Inner_Liquid", (0.0, 0.0, -dimensions[1] * 0.10), dimensions[0] * 0.36, dimensions[1] * 0.45, liquid, 24)
        add_cylinder("Stopper_And_Trim", (0.0, 0.0, dimensions[1] * 0.55), dimensions[0] * 0.18, dimensions[1] * 0.22, primary, 16)
    else:
        add_cube("ItemBody", (0.0, 0.0, 0.0), dimensions, primary, 0.025)


def build_station(spec):
    dimensions = parse_dimensions(spec["dimensions_m"])
    primary = make_material(spec["id"] + "_Primary", spec, "primary")
    accent = make_material(spec["id"] + "_Accent", spec, "accent")
    add_cube("Base", (0.0, dimensions[1] * 0.12, 0.0), (dimensions[0], dimensions[1] * 0.24, dimensions[2]), primary, 0.08)
    add_cube("Structure", (0.0, dimensions[1] * 0.55, 0.0), (dimensions[0] * 0.72, dimensions[1] * 0.72, dimensions[2] * 0.72), accent, 0.06)
    add_empty("VFX_Origin", (0.0, dimensions[1] * 0.70, 0.0))


def build_asset(spec):
    category = spec["category"]
    if category == "mobs":
        return build_mob(spec)
    if category in ("armor", "attire"):
        return build_humanoid(spec)
    if category in ("weapons", "ammo", "hooks"):
        build_weapon(spec)
        return None
    if category == "items":
        build_item(spec)
        return None
    if category in ("stations", "vehicles"):
        build_station(spec)
        return None
    raise ValueError("Unknown category: %s" % category)


def apply_collision_suffix(root_objects, suffix):
    for obj in root_objects:
        if obj.type == "MESH":
            obj.name = "%s%s" % (obj.name, suffix)


def export_asset(asset_id, spec):
    reset_scene()
    root = build_asset(spec)
    objects = [obj for obj in bpy.context.scene.objects if obj.type in ("MESH", "EMPTY", "ARMATURE")]
    apply_lod_budget(spec)
    apply_collision_suffix(objects, spec.get("collision_suffix", "-col"))
    if root and root.type == "ARMATURE":
        stash_actions(root)
    for obj in objects:
        obj.select_set(True)
    bpy.context.view_layer.objects.active = root if root else next((obj for obj in objects if obj.type == "MESH"), None)
    category_dir = ASSET_CATEGORY_DIRS[spec["category"]]
    output_dir = os.path.join(OUTPUT_ROOT, category_dir)
    os.makedirs(output_dir, exist_ok=True)
    output_path = os.path.join(output_dir, asset_id + ".glb")
    bpy.ops.export_scene.gltf(
        filepath=output_path,
        export_format="GLB",
        export_yup=True,
        export_apply=True,
        export_animations=True,
        export_nla_strips=True,
        export_skins=True,
        export_cameras=False,
        export_lights=False,
    )
    print("Generated %s" % output_path)


def main():
    with open(MANIFEST_PATH, "r", encoding="utf-8") as manifest_file:
        manifest = json.load(manifest_file)
    assets = manifest["assets"]
    if len(assets) != 145:
        raise ValueError("Expected 145 assets, found %d" % len(assets))
    selected = os.environ.get("ASSET_3D_IDS", "").strip()
    selected_ids = {item.strip() for item in selected.split(",") if item.strip()}
    for asset_id, spec in assets.items():
        if selected_ids and asset_id not in selected_ids:
            continue
        export_asset(asset_id, spec)


if __name__ == "__main__":
    main()