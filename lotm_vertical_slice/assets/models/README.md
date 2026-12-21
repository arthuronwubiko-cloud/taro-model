# Option A — External `.glb` Character, Creature, Weapon & Animation Pipeline

*Legends of the Taros* ships with procedural skeletal rigs (`HumanoidRig`, `HumanoidAnimator`, and `CreatureRig`), **`145` Manifest GLBs**, **`40` Studio GLBs**, and **`177` verified commercial-safe third-party asset records** (see [`../LEGAL_AND_ATTRIBUTION.md`](../LEGAL_AND_ATTRIBUTION.md)), and automatically loads any high-fidelity `.glb` (glTF 2.0) models or motion-captured animations placed in this directory — with zero code changes needed.

---

## 1. Drop-In File Paths

Place your exported `.glb` files in the matching path (leave any slot empty to keep using the built-in procedural rig):

| Slot | Path | Notes |
| :--- | :--- | :--- |
| **Player Character** | `res://assets/models/player.glb` | Adopts the model's `Skeleton3D`, binds all 7 equipment sockets, and preserves PBR materials (`material_overlay` used for Armament coating). |
| **Shared Humanoid Mocap** | `res://assets/models/animations/humanoid.glb` | Optional `.glb` whose embedded `AnimationPlayer` clips override matching procedural clips (`idle`, `walk_fwd`, `run_fwd`, `combo_1`–`3`, etc.). |
| **NPCs (Specific / Default)** | `res://assets/models/npcs/<npc_id>.glb` or `npc_default.glb` | Example: `npc_captain.glb`, `npc_isolde.glb`, `npc_orin.glb`. Falls back to `npc_default.glb`, then procedural `HumanoidRig`. |
| **Creatures** | `res://assets/models/creatures/<archetype>.glb` | Supported archetypes: `alpha_rex`, `raptor`, `biped`, `quadruped`, `titan`, `golem`, `oni`, `arachnid`, `wyvern`, `serpent`. |
| **Weapons / Hooks / Staves** | `res://assets/models/weapons/<id>.glb` | Falls back to `sword.glb`, `hook.glb`, or `staff.glb`, then the sculpted procedural weapon. |

---

## 2. Exporting from Blender, Mixamo, or Unreal Engine 5 / Fab

1. **Blender:** File → Export → glTF 2.0 (`.glb`), enable **Format: glTF Binary (.glb)**, **Include: Selected Objects / Custom Properties**, **Animation: Export Animations + Optimize Animation Size**, and keep armature facing `-Z` forward, `+Y` up (`+Y Up` checked).
2. **Unreal Engine 5 / Fab:** Select the Skeletal Mesh (or Animation Sequence) in the Content Browser → **Asset Actions → Export...** → choose **glTF Binary (`.glb`)** (or export FBX into Blender and re-export `.glb`).
3. **Mixamo:** Download characters/clips as **FBX for Unity / FBX**, import into Blender, and export as `.glb` (or combine multiple actions onto NLA tracks into `animations/humanoid.glb`).

---

## 3. Recommended Godot 4.3 Retargeting Step (In Editor)

When adding a new humanoid `.glb` in the Godot Editor:

1. Double-click the `.glb` in the **FileSystem** dock to open **Advanced Import Settings**.
2. Click the `Skeleton3D` node → **Retarget → Bone Map** → select **New BoneMap**.
3. Inside the BoneMap resource, set **Profile** to **`SkeletonProfileHumanoid`** (Godot auto-maps Mixamo, UE5 Mannequin, and Rigify bones).
4. Enable **Rest Fixer → Fix Silhouette** and **Overwrite Axis** so animations share identical rest orientations, then click **Reimport**.
5. For un-retargeted Mixamo / UE5 / Rigify skeletons, `HumanoidRig` and `HumanoidAnimator` also resolve common bone aliases at runtime (`mixamorig:*`, `hand_r`, `DEF-hand.R`, etc.).

---

## 4. Supported Animation Clip Names

Embedded clips in `player.glb` or `animations/humanoid.glb` automatically replace matching procedural clips:

- **Locomotion:** `idle`, `walk_fwd` (`walk`), `walk_back`, `walk_left`, `walk_right`, `run_fwd` (`run`, `sprint`), `run_back`, `run_left`, `run_right`, `crouch_idle`, `crouch_walk`, `jump_rise` (`jump`), `fall_loop` (`fall`), `land_recover` (`land`), `dodge_roll` (`dodge`, `roll`), `seated` (`sit`).
- **Combat:** `combo_1` (`attack_1`), `combo_2` (`attack_2`), `combo_3` (`attack_3`), `parry_guard` (`parry`, `block`), `aim_stance` (`aim`).
- **Creatures:** `idle`, `walk` / `run`, `attack` / `windup` / `roar` / `bite`, `stun` / `hit`, `knockout` / `death`.

---

## 5. Performance Targets (`gl_compatibility` / Integrated GPUs)

- Keep character meshes between **8k–25k triangles** and textures at **1024×1024 or 2048×2048** (BC7/ETC2 VRAM compressed on import) for smooth 60 FPS on Intel Iris Plus and Apple Silicon laptops.
