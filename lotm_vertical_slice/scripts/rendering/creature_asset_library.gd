class_name CreatureAssetLibrary
extends RefCounted

## Maps every EnemyAI species to a CC0 Quaternius rigged creature (assets/third_party/creatures).
## Models are normalized (longest dimension -> TARGET_SIZE, feet on y=0) so no parts float; see LICENSES.json.

const TARGET_SIZE := 2.6

const SPECIES_MODELS := {
	"Mossback_Strider": "res://assets/third_party/creatures/q_animal_bull.glb",
	"Glimmer_Stag": "res://assets/third_party/creatures/q_animal_stag.glb",
	"Thorn_Raptor": "res://assets/third_party/creatures/q_monster_birb.glb",
	"Canopy_Stalker": "res://assets/third_party/creatures/q_animal_fox.glb",
	"Emerald_Mantis": "res://assets/third_party/creatures/q_monster_alien.glb",
	"Forest_Wyrm": "res://assets/third_party/creatures/q_monster_fly_dragon.glb",
	"Dune_Carapace": "res://assets/third_party/creatures/q_monster_fly_armabee_evolved.glb",
	"Sunscale_Scorpion": "res://assets/third_party/creatures/q_monster_blob_greenspikyblob.glb",
	"Sandstorm_Scarab": "res://assets/third_party/creatures/q_monster_fly_armabee.glb",
	"Mirage_Serpent": "res://assets/third_party/creatures/q_monster_fly_glub.glb",
	"Solar_Basilisk": "res://assets/third_party/creatures/q_monster_fly_glub_evolved.glb",
	"Frost_Direwolf": "res://assets/third_party/creatures/q_animal_wolf.glb",
	"Glacial_Mammoth": "res://assets/third_party/creatures/q_monster_yeti.glb",
	"Rime_Drake": "res://assets/third_party/creatures/q_monster_fly_dragon_evolved.glb",
	"Cryo_Wraith": "res://assets/third_party/creatures/q_monster_fly_ghost.glb",
	"Permafrost_Beetle": "res://assets/third_party/creatures/q_monster_blob_mushnub.glb",
	"Alley_Gargoyle": "res://assets/third_party/creatures/q_monster_fly_demon.glb",
	"Clockwork_Stalker": "res://assets/third_party/creatures/q_monster_fly_goleling.glb",
	"Steam_Sentinel": "res://assets/third_party/creatures/q_monster_fly_goleling_evolved.glb",
	"Oni_Hanpon": "res://assets/third_party/creatures/q_monster_demon.glb",
	"Oni_Tennen_Suit": "res://assets/third_party/creatures/q_monster_bluedemon.glb",
	"Ash_Wyvern": "res://assets/third_party/creatures/q_monster_fly_dragon.glb",
	"Magma_Golem": "res://assets/third_party/creatures/q_monster_fly_goleling_evolved.glb",
	"Cinder_Moth": "res://assets/third_party/creatures/q_monster_fly_hywirl.glb",
	"Obsidian_Oni": "res://assets/third_party/creatures/q_monster_orc_skull.glb",
	"Alpha_Taros_Rex": "res://assets/third_party/creatures/q_monster_dino.glb",
	"Tide_Snapper": "res://assets/third_party/creatures/q_monster_frog.glb",
	"Sea_Serpent": "res://assets/third_party/creatures/q_monster_blob_fish.glb",
	"Reef_Leviathan": "res://assets/third_party/creatures/q_monster_fish.glb",
	"Abyssal_Kraken": "res://assets/third_party/creatures/q_monster_fly_squidle.glb",
}

## species -> [tint colour, strength] for models reused by several species
const SPECIES_TINTS := {
	"Ash_Wyvern": [Color(0.85, 0.32, 0.18), 0.5],
	"Magma_Golem": [Color(0.95, 0.38, 0.10), 0.55],
	"Rime_Drake": [Color(0.55, 0.82, 1.0), 0.35],
	"Obsidian_Oni": [Color(0.12, 0.10, 0.16), 0.5],
	"Alpha_Taros_Rex": [Color(0.95, 0.75, 0.15), 0.35],
	"Steam_Sentinel": [Color(0.62, 0.66, 0.72), 0.4],
	"Cryo_Wraith": [Color(0.55, 0.85, 1.0), 0.3],
	"Mirage_Serpent": [Color(0.95, 0.78, 0.35), 0.35],
	"Solar_Basilisk": [Color(0.95, 0.55, 0.15), 0.35],
	"Sea_Serpent": [Color(0.2, 0.6, 0.8), 0.3],
	"Reef_Leviathan": [Color(0.15, 0.35, 0.7), 0.35],
	"Abyssal_Kraken": [Color(0.25, 0.12, 0.45), 0.45],
	"Frost_Direwolf": [Color(0.82, 0.9, 1.0), 0.45],
	"Glacial_Mammoth": [Color(0.85, 0.92, 1.0), 0.2],
	"Sunscale_Scorpion": [Color(0.85, 0.62, 0.25), 0.35],
	"Clockwork_Stalker": [Color(0.72, 0.55, 0.3), 0.4],
}

static var _cache: Dictionary = {}

static func has_species(species: String) -> bool:
	return SPECIES_MODELS.has(species) and ResourceLoader.exists(String(SPECIES_MODELS[species]))

static func get_tint(species: String) -> Array:
	return SPECIES_TINTS.get(species, [Color.WHITE, 0.0])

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
	var wrap := Node3D.new()
	wrap.name = "Creature_%s" % species
	wrap.add_child(inst)
	var box := _combined_aabb(inst)
	if box.size.length() > 0.001:
		var s := TARGET_SIZE / maxf(box.size.x, maxf(box.size.y, box.size.z))
		inst.scale = Vector3.ONE * s
		inst.position = Vector3(-(box.position.x + box.size.x * 0.5) * s, -box.position.y * s, -(box.position.z + box.size.z * 0.5) * s)
	return wrap

static func _combined_aabb(root: Node3D) -> AABB:
	var result := AABB()
	var first := true
	var stack: Array = [root]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n is MeshInstance3D and (n as MeshInstance3D).mesh != null:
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
	var options: Array = {
		"idle": ["Idle", "Flying_Idle", "Idle_loop"],
		"walk": ["Walk", "Run", "Gallop", "Fast_Flying", "Flying_Idle", "Walk_loop"],
		"attack": ["Attack", "Punch", "Headbutt", "Bite", "Attack_01"],
		"hit": ["HitReact", "Idle_HitReact1"],
		"death": ["Death"],
	}.get(kind, [])
	for n in options:
		if player.has_animation(n):
			return n
	return ""
