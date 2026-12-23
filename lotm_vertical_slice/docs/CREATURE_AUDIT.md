# Creature Model Audit (All 34 Species — v1.8.0)

All 34 species in `scripts/rendering/creature_asset_library.gd` (`SPECIES_MODELS`) were audited for model presence, forward orientation (`-Z` Godot convention), relative scale (against a `1.8 m` humanoid), AABB ground alignment (`min_y == 0` for non-fliers), and animation phase variety.

| Change | Scope | Detail |
| :--- | :--- | :--- |
| **Forward Orientation (`MODEL_YAW_OFFSET_DEG`)** | 14 Quaternius glTF packs | Rotated `180°` around Y so `+Z`-exported glTF creatures (`q_dino_*`, `q_animal_*`, `q_enemy_*`, `q_fish_*`) face Godot `-Z` forward along their movement direction. |
| **Per-Species Scale (`SPECIES_TARGET_SIZES`)** | All 34 species | Replaced the uniform `2.6 m` cap with biological sizing from `1.50 m` (`Cinder_Moth`) and `1.65 m` (`Canopy_Stalker`) up to `4.20 m` (`Ash_Wyvern`), `4.40 m` (`Alpha_Taros_Rex`), and `4.60 m` (`Taros_Element_Titan`). |
| **Ground Alignment** | All non-flier species | `CreatureAssetLibrary.instantiate()` computes the combined visible mesh AABB after stripping Blender helper meshes and shifts `inst.position.y = -box.position.y * s` so feet rest on `y = 0`; flyers use `FLYER_HOVER_OFFSETS`. |
| **Idle Phase Variety** | `enemy_ai.gd` | Randomized initial idle clip offset (`_anim_player.seek(randf() * length, true)`) so spawned packs do not animate in robotic lockstep. |
| **Bone Attachment Hygiene** | `enemy_ai.gd` | Reordered `BoneAttachment3D` leg-pivot setup (parent to skeleton before assigning `bone_name`) to eliminate `skeleton_updated` connect/disconnect spam. |
