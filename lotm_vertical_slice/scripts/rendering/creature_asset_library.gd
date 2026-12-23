class_name CreatureAssetLibrary
extends RefCounted

## Maps every EnemyAI species to a serious, full-body CC0 rigged creature (assets/third_party/creatures).
## Models are normalized (longest dimension -> TARGET_SIZE, feet on y=0) so no parts float; see LICENSES.json.

const TARGET_SIZE := 2.6

const SPECIES_MODELS := {
	"Mossback_Strider": "res://assets/third_party/creatures/q_dino_stegosaurus.glb",
	"Glimmer_Stag": "res://assets/third_party/creatures/q_animal_stag.glb",
	"Thorn_Raptor": "res://assets/third_party/creatures/q_dino_velociraptor.glb",
	"Canopy_Stalker": "res://assets/third_party/creatures/q_animal_fox.glb",
	"Emerald_Mantis": "res://assets/third_party/creatures/q_enemy_spider.glb",
	"Forest_Wyrm": "res://assets/third_party/creatures/oga_cethiel_dragon.glb",
	"Dune_Carapace": "res://assets/third_party/creatures/q_dino_triceratops.glb",
	"Sunscale_Scorpion": "res://assets/third_party/creatures/atlas_scorpio_05.glb",
	"Sandstorm_Scarab": "res://assets/third_party/creatures/q_enemy_wasp.glb",
	"Mirage_Serpent": "res://assets/third_party/creatures/q_enemy_snake_angry.glb",
	"Solar_Basilisk": "res://assets/third_party/creatures/q_enemy_snake_angry.glb",
	"Frost_Direwolf": "res://assets/third_party/creatures/q_animal_wolf.glb",
	"Glacial_Mammoth": "res://assets/third_party/creatures/q_animal_bull.glb",
	"Rime_Drake": "res://assets/third_party/creatures/oga_earth_dragon.glb",
	"Cryo_Wraith": "res://assets/third_party/creatures/atlas_seraph_03.glb",
	"Permafrost_Beetle": "res://assets/third_party/creatures/oga_hornet_wasp.glb",
	"Alley_Gargoyle": "res://assets/third_party/creatures/oga_vampire_bat.glb",
	"Clockwork_Stalker": "res://assets/third_party/creatures/atlas_scorpio_05.glb",
	"Steam_Sentinel": "res://assets/third_party/creatures/atlas_titan_06.glb",
	"Oni_Hanpon": "res://assets/third_party/creatures/oga_forest_monster.glb",
	"Oni_Tennen_Suit": "res://assets/third_party/creatures/atlas_ronin_04.glb",
	"Ash_Wyvern": "res://assets/third_party/creatures/oga_cethiel_dragon.glb",
	"Magma_Golem": "res://assets/third_party/creatures/atlas_titan_06.glb",
	"Cinder_Moth": "res://assets/third_party/creatures/oga_butterfly.glb",
	"Obsidian_Oni": "res://assets/third_party/creatures/atlas_vanguard_07.glb",
	"Alpha_Taros_Rex": "res://assets/third_party/creatures/q_dino_trex.glb",
	"Tide_Snapper": "res://assets/third_party/creatures/oga_swamp_limule.glb",
	"Sea_Serpent": "res://assets/third_party/creatures/q_enemy_snake.glb",
	"Reef_Leviathan": "res://assets/third_party/creatures/q_fish_shark.glb",
	"Abyssal_Kraken": "res://assets/third_party/creatures/q_fish_manta_ray.glb",
	"Taros_Element_Titan": "res://assets/third_party/creatures/atlas_titan_06.glb",
	"River_Leviathan_Croc": "res://assets/third_party/creatures/q_dino_velociraptor.glb",
	"Apex_Spine_Saurian": "res://assets/third_party/creatures/q_dino_stegosaurus.glb",
	"Ancient_Sea_Tortoise": "res://assets/third_party/creatures/q_dino_triceratops.glb",
}

## Hover altitude offsets (in model-root meters) for airborne / swimming creatures.
const FLYER_HOVER_OFFSETS := {
	"Forest_Wyrm": 1.35,
	"Sandstorm_Scarab": 1.15,
	"Rime_Drake": 1.65,
	"Cryo_Wraith": 1.25,
	"Permafrost_Beetle": 1.10,
	"Alley_Gargoyle": 1.45,
	"Ash_Wyvern": 1.85,
	"Cinder_Moth": 1.30,
	"Reef_Leviathan": 0.90,
	"Abyssal_Kraken": 1.40,
}

## Forward yaw fix (degrees) for glTF packs exported facing +Z instead of Godot's -Z forward.
const MODEL_YAW_OFFSET_DEG := {
	"q_dino_stegosaurus.glb": 180.0,
	"q_dino_velociraptor.glb": 180.0,
	"q_dino_triceratops.glb": 180.0,
	"q_dino_trex.glb": 180.0,
	"q_animal_stag.glb": 180.0,
	"q_animal_fox.glb": 180.0,
	"q_animal_wolf.glb": 180.0,
	"q_animal_bull.glb": 180.0,
	"q_enemy_spider.glb": 180.0,
	"q_enemy_wasp.glb": 180.0,
	"q_enemy_snake.glb": 180.0,
	"q_enemy_snake_angry.glb": 180.0,
	"q_fish_shark.glb": 180.0,
	"q_fish_manta_ray.glb": 180.0,
}

## Per-species target longest dimension (meters, relative to a 1.8 m humanoid) so moths/foxes
## don't match titans/T-Rexes in scale. Falls back to TARGET_SIZE (2.6 m).
const SPECIES_TARGET_SIZES := {
	"Canopy_Stalker": 1.65,
	"Cinder_Moth": 1.50,
	"Sandstorm_Scarab": 1.55,
	"Permafrost_Beetle": 1.60,
	"Alley_Gargoyle": 1.85,
	"Tide_Snapper": 1.75,
	"Emerald_Mantis": 1.95,
	"Sunscale_Scorpion": 2.05,
	"Clockwork_Stalker": 2.15,
	"Frost_Direwolf": 2.25,
	"Mirage_Serpent": 2.40,
	"Solar_Basilisk": 2.55,
	"Sea_Serpent": 2.85,
	"Glimmer_Stag": 2.65,
	"Thorn_Raptor": 2.60,
	"Cryo_Wraith": 2.55,
	"Oni_Tennen_Suit": 2.50,
	"Oni_Hanpon": 2.85,
	"Obsidian_Oni": 3.00,
	"Steam_Sentinel": 3.10,
	"Magma_Golem": 3.25,
	"River_Leviathan_Croc": 3.15,
	"Ancient_Sea_Tortoise": 3.20,
	"Dune_Carapace": 3.30,
	"Mossback_Strider": 3.40,
	"Apex_Spine_Saurian": 3.55,
	"Glacial_Mammoth": 3.65,
	"Reef_Leviathan": 3.60,
	"Abyssal_Kraken": 3.80,
	"Forest_Wyrm": 3.90,
	"Rime_Drake": 4.00,
	"Ash_Wyvern": 4.20,
	"Alpha_Taros_Rex": 4.40,
	"Taros_Element_Titan": 4.60,
}

## species -> [tint colour, strength] tuned for rich non-blown-out biome cohesion
const SPECIES_TINTS := {
	"Mossback_Strider": [Color(0.24, 0.42, 0.24), 0.52],
	"Thorn_Raptor": [Color(0.18, 0.36, 0.28), 0.48],
	"Canopy_Stalker": [Color(0.15, 0.26, 0.17), 0.72],
	"Emerald_Mantis": [Color(0.16, 0.52, 0.24), 0.46],
	"Forest_Wyrm": [Color(0.14, 0.38, 0.20), 0.80],
	"Dune_Carapace": [Color(0.58, 0.38, 0.20), 0.54],
	"Ash_Wyvern": [Color(0.56, 0.15, 0.10), 0.86],
	"Magma_Golem": [Color(0.26, 0.14, 0.10), 0.76],
	"Rime_Drake": [Color(0.24, 0.54, 0.82), 0.88],
	"Obsidian_Oni": [Color(0.14, 0.11, 0.20), 0.52],
	"Alpha_Taros_Rex": [Color(0.52, 0.12, 0.12), 0.58],
	"Steam_Sentinel": [Color(0.48, 0.40, 0.24), 0.46],
	"Cryo_Wraith": [Color(0.32, 0.58, 0.78), 0.56],
	"Mirage_Serpent": [Color(0.64, 0.46, 0.18), 0.72],
	"Solar_Basilisk": [Color(0.70, 0.34, 0.10), 0.76],
	"Cinder_Moth": [Color(0.62, 0.20, 0.08), 0.84],
	"Tide_Snapper": [Color(0.14, 0.36, 0.42), 0.62],
	"Sea_Serpent": [Color(0.10, 0.34, 0.52), 0.74],
	"Reef_Leviathan": [Color(0.05, 0.20, 0.36), 0.88, Color(0.14, 0.36, 0.50)],
	"Abyssal_Kraken": [Color(0.14, 0.10, 0.30), 0.82],
	"Frost_Direwolf": [Color(0.42, 0.54, 0.68), 0.68],
	"Glacial_Mammoth": [Color(0.36, 0.48, 0.62), 0.68],
	"Sunscale_Scorpion": [Color(0.64, 0.42, 0.14), 0.70],
	"Clockwork_Stalker": [Color(0.36, 0.30, 0.24), 0.46],
	"Permafrost_Beetle": [Color(0.22, 0.44, 0.66), 0.86],
	"Alley_Gargoyle": [Color(0.24, 0.20, 0.28), 0.74],
	"Oni_Hanpon": [Color(0.48, 0.14, 0.14), 0.82],
	"Oni_Tennen_Suit": [Color(0.20, 0.26, 0.48), 0.42],
	"Taros_Element_Titan": [Color(0.20, 0.14, 0.38), 0.80],
	"River_Leviathan_Croc": [Color(0.18, 0.34, 0.20), 0.76],
	"Apex_Spine_Saurian": [Color(0.46, 0.14, 0.16), 0.76],
	"Ancient_Sea_Tortoise": [Color(0.16, 0.38, 0.36), 0.74],
}

static var _cache: Dictionary = {}

static func has_species(species: String) -> bool:
	return SPECIES_MODELS.has(species) and ResourceLoader.exists(String(SPECIES_MODELS[species]))

static func get_tint(species: String) -> Array:
	return SPECIES_TINTS.get(species, [Color.WHITE, 0.0])

static func get_hover_offset(species: String) -> float:
	return float(FLYER_HOVER_OFFSETS.get(species, 0.0))

static func is_flyer(species: String) -> bool:
	return FLYER_HOVER_OFFSETS.has(species)

static func get_target_size(species: String) -> float:
	return float(SPECIES_TARGET_SIZES.get(species, TARGET_SIZE))

static func instantiate(species: String) -> Node3D:
	if not has_species(species):
		return null
	var path := String(SPECIES_MODELS[species])
	if not _cache.has(path):
		_cache[path] = load(path)
	var ps := _cache[path] as PackedScene
	if ps == null:
		return null
	var inst := ps.instantiate() as Node3D
	if inst == null:
		return null
	_strip_helper_meshes(inst, path.get_file())
	_bind_empty_skinned_meshes(inst)
	var wrap := Node3D.new()
	wrap.name = "Creature_%s" % species
	wrap.add_child(inst)
	var box := _combined_aabb(inst)
	if box.size.length() > 0.001:
		var target_sz := get_target_size(species)
		var s := target_sz / maxf(box.size.x, maxf(box.size.y, box.size.z))
		inst.scale = Vector3.ONE * s
		inst.position = Vector3(-(box.position.x + box.size.x * 0.5) * s, -box.position.y * s, -(box.position.z + box.size.z * 0.5) * s)
	var yaw_off := float(MODEL_YAW_OFFSET_DEG.get(path.get_file(), 0.0))
	if absf(yaw_off) > 0.001:
		wrap.rotation_degrees.y = yaw_off
	return wrap

## Remove stray Blender export helper meshes (Icosphere, Plane, Root) and duplicate static
## bat variants so AABB normalization and rendering only see the true animated creature mesh.
static func _strip_helper_meshes(root: Node, file_name: String) -> void:
	var to_remove: Array[Node] = []
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		var nl := String(n.name).to_lower()
		var drop := false
		if n is MeshInstance3D:
			if nl.begins_with("icosphere") or nl == "plane" or nl == "root":
				drop = true
			elif file_name == "oga_vampire_bat.glb" and String(n.name) != "Bat_LP_Anim":
				drop = true
		if drop:
			to_remove.append(n)
			continue
		for c in n.get_children():
			stack.append(c)
	for n in to_remove:
		if n is MeshInstance3D:
			(n as MeshInstance3D).visible = false
			(n as MeshInstance3D).mesh = null
		if n.get_parent() != null:
			n.get_parent().remove_child(n)
		n.free()

static func _combined_aabb(root: Node3D) -> AABB:
	var result := AABB()
	var first := true
	var stack: Array = [root]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n is MeshInstance3D and (n as MeshInstance3D).mesh != null and (n as MeshInstance3D).visible:
			var mi := n as MeshInstance3D
			var xf: Transform3D = _relative_transform(mi, root)
			var b := xf * mi.mesh.get_aabb()
			result = b if first else result.merge(b)
			first = false
		for c in n.get_children():
			stack.append(c)
	return result

static func _relative_transform(node: Node3D, root: Node3D) -> Transform3D:
	var t := Transform3D.IDENTITY
	var cur: Node = node
	while cur != null and cur != root.get_parent():
		if cur is Node3D:
			t = (cur as Node3D).transform * t
		cur = cur.get_parent()
	return t

## Resolve a logical clip (idle/walk/attack/hit/death) to whichever clip name the pack ships.
static func resolve_clip(player: AnimationPlayer, kind: String) -> String:
	if player == null:
		return ""
	var options: Array = {
		"idle": ["Idle", "Flying_Idle", "Idle_loop", "Sentinel", "Stand", "Bat_Flying", "Flying", "Armature|Swim", "walk", "run"],
		"walk": ["Walk", "Run", "Gallop", "Forward", "Flight", "Fast_Flying", "Flying_Idle", "Bat_Flying", "Flying", "Armature|Swim", "Walk_loop", "walk", "run"],
		"attack": ["Attack", "Attack.000", "Attack.001", "Bat_Attack", "ClawSlash", "StingerStrike", "RocketPunch", "ChestBeam", "SwordSlash", "SwordCombo", "RifleBurst", "PunchCombo", "Punch", "Headbutt", "Bite", "Attack_01"],
		"hit": ["HitReact", "Idle_HitReact1", "HitChest", "HitHead", "Knockback", "SwordBlock", "ShieldGuard"],
		"death": ["Death", "Die", "Dying", "Bat_Die", "Die.000"],
	}.get(kind, [])
	for n in options:
		if player.has_animation(n):
			return n
	# Substring fallback for prefixed armature names (e.g. "Armature|TRex_Idle", "SpiderArmature|Spider_Walk")
	var keywords: Array = {
		"idle": ["idle", "sentinel", "stand", "flying", "swim", "sit"],
		"walk": ["walk", "run", "gallop", "forward", "flight", "flying", "swim"],
		"attack": ["attack", "slash", "stinger", "punch", "beam", "burst", "bite", "headbutt"],
		"hit": ["hit", "knockback", "hurt", "block"],
		"death": ["death", "die", "dying"],
	}.get(kind, [])
	var anim_list: PackedStringArray = player.get_animation_list()
	for kw in keywords:
		for aname in anim_list:
			var low := String(aname).to_lower()
			if low.contains("preview"):
				continue
			if low.contains(String(kw)):
				return String(aname)
	# Final fallback for single-clip generic exports (e.g. oga_earth_dragon.glb "metarig|...Action")
	if kind == "idle" or kind == "walk":
		for aname in anim_list:
			var low := String(aname).to_lower()
			if not low.contains("preview") and not low.contains("reset") and not low.contains("t-pose"):
				return String(aname)
	return ""


## Returns a statically typed CreatureSpeciesResource for the given species (U6).
static func get_species_resource(species: String) -> CreatureSpeciesResource:
	if not SPECIES_MODELS.has(species):
		return null
	var res := CreatureSpeciesResource.new()
	res.species_id = species
	res.model_path = String(SPECIES_MODELS[species])
	res.target_size_m = get_target_size(species)
	res.hover_offset_m = get_hover_offset(species)
	res.is_flyer = is_flyer(species)
	res.yaw_offset_deg = float(MODEL_YAW_OFFSET_DEG.get(res.model_path.get_file(), 0.0))
	var tint_arr: Array = get_tint(species)
	if tint_arr.size() >= 2:
		res.tint_color = tint_arr[0] as Color
		res.tint_strength = float(tint_arr[1])
	return res

## Godot 4.6 GLB imports can leave MeshInstance3D.skeleton empty even when a Skin is present.
static func _bind_empty_skinned_meshes(root: Node) -> void:
	var skel: Skeleton3D = NodeUtils.find_skeleton_recursive(root)
	if skel == null:
		return
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n is MeshInstance3D:
			var mi := n as MeshInstance3D
			if mi.skin != null and mi.skeleton.is_empty():
				mi.skeleton = mi.get_path_to(skel)
		for c in n.get_children():
			stack.append(c)
