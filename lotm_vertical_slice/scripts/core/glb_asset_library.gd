class_name GlbAssetLibrary
extends RefCounted

## Cached GLB runtime loader & PBR material/animation helper for Legends of the Taros.
## - Loads each of the 40 Studio GLB keys at most once per session (ResourceLoader when imported,
##   or GLTFDocument packed into PackedScene + freeing the temporary Node3D when raw).
## - Preserves baked Cycles 1024px/2048px albedo/normal/roughness/metallic/ao/orm textures when
##   applying Apex colorways via apply_pbr_tint(), enforces the #12141A albedo floor, disables
##   uv1_triplanar on textured/UV0/skinned meshes, and shares tinted material RIDs across surfaces.
##
## Supported MODEL_PATHS keys (40 Studio GLBs):
## - Humanoids (6): human_male, human_female, human_male_hero, human_female_hero,
##   human_male_full, human_female_full
## - Creatures (6): ogre, goblin, quadruped, dragon, serpent, spider
## - Weapons & Shields (12): sword, shield, axe, war_hammer, mace, spear, dagger, bow,
##   crossbow, staff, flintlock_pistol, blaster
## - Tools & Props (16): hammer, pickaxe, shovel, wrench, saw, torch, lantern, fishing_rod,
##   crate, barrel, chair, table, lamp_post, tree_lowpoly, rock, house_basic

const ALBEDO_FLOOR := Color(0.0706, 0.0784, 0.1020, 1.0) # #12141A

const MODEL_PATHS := {
	"human_male": "res://assets/models/studio/human_anime_male.glb",
	"human_female": "res://assets/models/studio/human_anime_female.glb",
	"human_male_hero": "res://assets/models/studio/human_anime_male_hero.glb",
	"human_female_hero": "res://assets/models/studio/human_anime_female_hero.glb",
	"human_male_full": "res://assets/models/studio/human_anime_male_full.glb",
	"human_female_full": "res://assets/models/studio/human_anime_female_full.glb",
	"ogre": "res://assets/models/studio/ogre.glb",
	"goblin": "res://assets/models/studio/goblin.glb",
	"quadruped": "res://assets/models/studio/quadruped.glb",
	"dragon": "res://assets/models/studio/dragon.glb",
	"serpent": "res://assets/models/studio/serpent.glb",
	"spider": "res://assets/models/studio/spider.glb",
	"sword": "res://assets/models/studio/sword.glb",
	"shield": "res://assets/models/studio/shield.glb",
	"axe": "res://assets/models/studio/axe.glb",
	"war_hammer": "res://assets/models/studio/war_hammer.glb",
	"mace": "res://assets/models/studio/mace.glb",
	"spear": "res://assets/models/studio/spear.glb",
	"dagger": "res://assets/models/studio/dagger.glb",
	"bow": "res://assets/models/studio/bow.glb",
	"crossbow": "res://assets/models/studio/crossbow.glb",
	"staff": "res://assets/models/studio/staff.glb",
	"flintlock_pistol": "res://assets/models/studio/flintlock_pistol.glb",
	"blaster": "res://assets/models/studio/blaster.glb",
	"hammer": "res://assets/models/studio/hammer.glb",
	"pickaxe": "res://assets/models/studio/pickaxe.glb",
	"shovel": "res://assets/models/studio/shovel.glb",
	"wrench": "res://assets/models/studio/wrench.glb",
	"saw": "res://assets/models/studio/saw.glb",
	"torch": "res://assets/models/studio/torch.glb",
	"lantern": "res://assets/models/studio/lantern.glb",
	"fishing_rod": "res://assets/models/studio/fishing_rod.glb",
	"crate": "res://assets/models/studio/crate.glb",
	"barrel": "res://assets/models/studio/barrel.glb",
	"chair": "res://assets/models/studio/chair.glb",
	"table": "res://assets/models/studio/table.glb",
	"lamp_post": "res://assets/models/studio/lamp_post.glb",
	"tree_lowpoly": "res://assets/models/studio/tree_lowpoly.glb",
	"rock": "res://assets/models/studio/rock.glb",
	"house_basic": "res://assets/models/studio/house_basic.glb",
	"ual_animations": "res://assets/third_party/characters/ual_animations.glb",
	"char_noble_male_parted": "res://assets/third_party/characters/Noble_Male_SimpleParted.glb",
	"char_noble_male_buzzed": "res://assets/third_party/characters/Noble_Male_Buzzed.glb",
	"char_noble_female_long": "res://assets/third_party/characters/Noble_Female_Long.glb",
	"char_noble_female_buns": "res://assets/third_party/characters/Noble_Female_Buns.glb",
	"char_knight_male": "res://assets/third_party/characters/Knight_Male.glb",
	"char_knight_female": "res://assets/third_party/characters/Knight_Female.glb",
	"char_ranger_male_parted": "res://assets/third_party/characters/Ranger_Male_SimpleParted.glb",
	"char_ranger_male_buzzed": "res://assets/third_party/characters/Ranger_Male_Buzzed.glb",
	"char_ranger_female_long": "res://assets/third_party/characters/Ranger_Female_Long.glb",
	"char_ranger_female_buns": "res://assets/third_party/characters/Ranger_Female_Buns.glb",
	"char_wizard_male_parted": "res://assets/third_party/characters/Wizard_Male_SimpleParted.glb",
	"char_wizard_male_buzzed": "res://assets/third_party/characters/Wizard_Male_Buzzed.glb",
	"char_wizard_female_long": "res://assets/third_party/characters/Wizard_Female_Long.glb",
	"char_wizard_female_buns": "res://assets/third_party/characters/Wizard_Female_Buns.glb",
	"char_peasant_male_parted": "res://assets/third_party/characters/Peasant_Male_SimpleParted.glb",
	"char_peasant_male_buzzed": "res://assets/third_party/characters/Peasant_Male_Buzzed.glb",
	"char_peasant_female_long": "res://assets/third_party/characters/Peasant_Female_Long.glb",
	"char_peasant_female_buns": "res://assets/third_party/characters/Peasant_Female_Buns.glb",
	"char_vm_blacksmith": "res://assets/third_party/characters/vm_blacksmith_npc.glb",
	"char_vm_forest_elf": "res://assets/third_party/characters/vm_forest_elf.glb",
	"char_vm_golden_oracle": "res://assets/third_party/characters/vm_golden_oracle.glb",
	"char_vm_straw_hat_farmer": "res://assets/third_party/characters/vm_straw_hat_farmer.glb",
	"char_vm_vampire_elf": "res://assets/third_party/characters/vm_vampire_elf.glb",
	"char_vm_burgundy_witch": "res://assets/third_party/characters/vm_burgundy_witch.glb",
	"char_vm_masked_jester": "res://assets/third_party/characters/vm_masked_jester.glb",
	"char_vm_elf_officer": "res://assets/third_party/characters/vm_elf_officer.glb"
}

static var _packed_cache: Dictionary = {}
static var _failed_keys: Dictionary = {}
static var _tinted_material_cache: Dictionary = {}
static var _tex_cache: Dictionary = {}

static func clear_cache() -> void:
	_packed_cache.clear()
	_failed_keys.clear()
	_tinted_material_cache.clear()
	_tex_cache.clear()

static func _assign_owner_recursive(node: Node, owner_node: Node) -> void:
	if node != owner_node:
		node.owner = owner_node
	for child in node.get_children():
		_assign_owner_recursive(child, owner_node)

static func load_texture(res_path: String) -> Texture2D:
	if res_path.is_empty():
		return null
	if _tex_cache.has(res_path):
		return _tex_cache[res_path] as Texture2D
	var tex: Texture2D = null
	if ResourceLoader.exists(res_path):
		tex = ResourceLoader.load(res_path) as Texture2D
	if tex == null:
		var abs_path := ProjectSettings.globalize_path(res_path)
		if FileAccess.file_exists(res_path) or FileAccess.file_exists(abs_path):
			var img := Image.load_from_file(abs_path)
			if img != null and not img.is_empty():
				tex = ImageTexture.create_from_image(img)
	if tex != null:
		_tex_cache[res_path] = tex
	return tex

static func instantiate(key: String, cast_shadows: bool = true) -> Node3D:
	if _failed_keys.has(key) or not MODEL_PATHS.has(key):
		return null
	var res_path := String(MODEL_PATHS[key])
	var inst := instantiate_path(res_path, cast_shadows)
	if inst == null:
		_failed_keys[key] = true
	return inst

static func instantiate_path(res_path: String, cast_shadows: bool = true) -> Node3D:
	if res_path.is_empty() or _failed_keys.has(res_path):
		return null
	if not _packed_cache.has(res_path):
		if ResourceLoader.exists(res_path):
			var res := ResourceLoader.load(res_path)
			if res is PackedScene:
				_packed_cache[res_path] = res
		if not _packed_cache.has(res_path):
			var abs_path := ProjectSettings.globalize_path(res_path)
			if FileAccess.file_exists(res_path) or FileAccess.file_exists(abs_path):
				var doc := GLTFDocument.new()
				var state := GLTFState.new()
				var err: int = doc.append_from_file(abs_path, state)
				if err == OK:
					var root_node: Node = doc.generate_scene(state)
					if root_node is Node3D:
						_assign_owner_recursive(root_node, root_node)
						var packed := PackedScene.new()
						if packed.pack(root_node) == OK:
							_packed_cache[res_path] = packed
						NodeUtils.clear_meshes_recursive(root_node)
						root_node.free()
					elif root_node != null:
						NodeUtils.clear_meshes_recursive(root_node)
						root_node.free()

	var inst: Node3D = null
	if _packed_cache.has(res_path):
		var ps: PackedScene = _packed_cache[res_path] as PackedScene
		if ps != null:
			var n: Node = ps.instantiate()
			if n is Node3D:
				inst = n as Node3D
			elif n != null:
				NodeUtils.clear_meshes_recursive(n)
				n.free()

	if inst == null:
		_failed_keys[res_path] = true
		return null

	if not cast_shadows:
		set_shadow_casting(inst, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
	return inst

static func set_shadow_casting(root: Node, mode: GeometryInstance3D.ShadowCastingSetting) -> void:
	if root is GeometryInstance3D:
		(root as GeometryInstance3D).cast_shadow = mode
	for child in root.get_children():
		set_shadow_casting(child, mode)

static func _has_any_texture(bm: BaseMaterial3D) -> bool:
	if (
		bm.albedo_texture != null
		or bm.normal_texture != null
		or bm.roughness_texture != null
		or bm.metallic_texture != null
		or bm.ao_texture != null
		or bm.emission_texture != null
	):
		return true
	if bm is ORMMaterial3D and (bm as ORMMaterial3D).orm_texture != null:
		return true
	return false

static func apply_pbr_tint(
	root: Node,
	primary: Color,
	accent: Color,
	emission_col: Color = Color.BLACK,
	emission_energy: float = 0.0,
	tint_strength: float = 0.48
) -> void:
	if root == null:
		return
	var meshes: Array[MeshInstance3D] = []
	_collect_meshes(root, meshes)
	for mi in meshes:
		if mi.mesh == null:
			continue
		var is_skinned: bool = (mi.skin != null) or (mi.get_parent() is Skeleton3D)
		var mi_name_l := mi.name.to_lower()
		var surf_cnt: int = mi.mesh.get_surface_count()
		for s in range(surf_cnt):
			var base_mat: Material = mi.get_active_material(s)
			if base_mat is BaseMaterial3D:
				var bm := base_mat as BaseMaterial3D
				var mat_name_l := bm.resource_name.to_lower()
				var is_accent: bool = (
					mi_name_l.contains("horn")
					or mi_name_l.contains("wing")
					or mi_name_l.contains("crest")
					or mi_name_l.contains("pauldron")
					or mat_name_l.contains("trim")
					or mat_name_l.contains("accent")
					or mat_name_l.contains("secondary")
					or s > 0
				)
				var target_col: Color = accent if is_accent else primary
				var emit_on_surface: bool = emission_energy > 0.01 and is_accent
				var has_uv0: bool = false
				if mi.mesh is ArrayMesh:
					has_uv0 = ((mi.mesh as ArrayMesh).surface_get_format(s) & Mesh.ARRAY_FORMAT_TEX_UV) != 0
				elif mi.mesh is PrimitiveMesh:
					has_uv0 = true
				var force_no_triplanar: bool = _has_any_texture(bm) or has_uv0 or is_skinned

				var cache_key := "%d|%s|%s|%s|%.2f|%.3f|%s" % [
					bm.get_instance_id(),
					target_col.to_html(true),
					str(emit_on_surface),
					emission_col.to_html(true),
					emission_energy,
					tint_strength,
					str(force_no_triplanar),
				]
				if _tinted_material_cache.has(cache_key):
					var cached_mat: BaseMaterial3D = _tinted_material_cache[cache_key] as BaseMaterial3D
					if cached_mat != null:
						mi.set_surface_override_material(s, cached_mat)
						continue

				var m: BaseMaterial3D = bm.duplicate() as BaseMaterial3D
				# Preserve baked Cycles albedo/normal/roughness/metallic/ao/orm textures while tinting cleanly
				var tinted: Color = bm.albedo_color.lerp(target_col, clampf(tint_strength, 0.0, 1.0))
				tinted.r = maxf(tinted.r, ALBEDO_FLOOR.r)
				tinted.g = maxf(tinted.g, ALBEDO_FLOOR.g)
				tinted.b = maxf(tinted.b, ALBEDO_FLOOR.b)
				m.albedo_color = tinted
				if force_no_triplanar:
					m.uv1_triplanar = false
					m.uv1_world_triplanar = false
				if emit_on_surface:
					m.emission_enabled = true
					m.emission = emission_col
					m.emission_energy_multiplier = emission_energy
				_tinted_material_cache[cache_key] = m
				mi.set_surface_override_material(s, m)

static func play_animation(root: Node, candidates: Array[String], loop_linear: bool = true) -> void:
	var ap := _find_animation_player(root)
	if ap == null:
		return
	for cname in candidates:
		if ap.has_animation(cname):
			if ap.current_animation == cname and ap.is_playing():
				return
			var anim := ap.get_animation(cname)
			if anim:
				anim.loop_mode = Animation.LOOP_LINEAR if loop_linear else Animation.LOOP_NONE
			ap.play(cname, 0.14)
			return

static func _collect_meshes(node: Node, out: Array[MeshInstance3D]) -> void:
	if node is MeshInstance3D:
		out.append(node as MeshInstance3D)
	for c in node.get_children():
		_collect_meshes(c, out)

static func _find_animation_player(node: Node) -> AnimationPlayer:
	if node is AnimationPlayer:
		return node as AnimationPlayer
	for c in node.get_children():
		var found := _find_animation_player(c)
		if found:
			return found
	return null

static func find_skeleton(node: Node) -> Skeleton3D:
	if node is Skeleton3D:
		return node as Skeleton3D
	for c in node.get_children():
		var found := find_skeleton(c)
		if found:
			return found
	return null
