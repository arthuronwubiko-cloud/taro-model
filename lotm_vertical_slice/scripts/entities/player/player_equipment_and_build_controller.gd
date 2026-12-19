class_name PlayerEquipmentAndBuildController
extends RefCounted

## Handles equipped weapon/hook/armor visuals, proximity interaction, resource harvesting,
## build & terraform mode, cursor preview, torch toggle, and holographic waypoint pings.

var _player: PlayerController

func _init(player_ref: PlayerController) -> void:
	_player = player_ref

func update_equipped_weapon_shot_flex(draw_amount: float, is_firing: bool) -> void:
	if _player._equipped_weapon_glb == null or not is_instance_valid(_player._equipped_weapon_glb):
		return
	var d: float = clampf(draw_amount, 0.0, 1.0)
	var meshes: Array[MeshInstance3D] = []
	NodeUtils.collect_meshes_recursive(_player._equipped_weapon_glb, meshes)
	for mi in meshes:
		if mi.mesh != null:
			var bs_draw: int = mi.find_blend_shape_by_name(&"draw_string")
			if bs_draw >= 0:
				mi.set_blend_shape_value(bs_draw, d)
			var bs_cocked: int = mi.find_blend_shape_by_name(&"string_cocked")
			if bs_cocked >= 0:
				mi.set_blend_shape_value(bs_cocked, 0.0 if is_firing else d)
	var limb_upper: Node3D = NodeUtils.find_node_by_name_any(_player._equipped_weapon_glb, ["Limb_Upper", "Limb_-1", "bow_limb_upper"]) as Node3D
	if limb_upper != null:
		limb_upper.rotation.x = lerpf(0.0, -0.22, d)
	var limb_lower: Node3D = NodeUtils.find_node_by_name_any(_player._equipped_weapon_glb, ["Limb_Lower", "Limb_1", "bow_limb_lower"]) as Node3D
	if limb_lower != null:
		limb_lower.rotation.x = lerpf(0.0, 0.22, d)
	var bowstring: Node3D = NodeUtils.find_node_by_name_any(_player._equipped_weapon_glb, ["Bowstring", "bow_string"]) as Node3D
	if bowstring != null:
		bowstring.position.z = lerpf(0.0, 0.28, d)
	var prod_l: Node3D = NodeUtils.find_node_by_name_any(_player._equipped_weapon_glb, ["Steel_Prod", "crossbow_prod_L"]) as Node3D
	if prod_l != null:
		prod_l.rotation.y = lerpf(0.0, 0.14, d)
	var prod_r: Node3D = NodeUtils.find_node_by_name_any(_player._equipped_weapon_glb, ["crossbow_prod_R"]) as Node3D
	if prod_r != null:
		prod_r.rotation.y = lerpf(0.0, -0.14, d)
	var bolt: Node3D = NodeUtils.find_node_by_name_any(_player._equipped_weapon_glb, ["Loaded_Bolt"]) as Node3D
	if bolt != null:
		bolt.visible = not is_firing
		bolt.position.z = lerpf(0.0, 0.22, d)

func equip_glb_in_weapon_joint(asset_id: String) -> bool:
	if _player.weapon_joint == null or asset_id.is_empty():
		return false
	var spec: Dictionary = Asset3DSpecRegistry.get_asset(asset_id)
	var glb_path: String = String(spec.get("glb_path", ""))
	if glb_path.is_empty() or not ResourceLoader.exists(glb_path):
		return false
	var glb_node: Node3D = Model3DLoader.load_asset(asset_id)
	if glb_node == null:
		return false
	_player._equipped_weapon_glb = glb_node
	_player.weapon_joint.add_child(glb_node)
	var grip_socket: Node3D = NodeUtils.find_node_by_name_recursive(glb_node, "Grip_Socket") as Node3D
	if grip_socket != null:
		var rel_xf := Transform3D.IDENTITY
		var cur: Node = grip_socket
		while cur != null and cur != glb_node:
			if cur is Node3D:
				rel_xf = (cur as Node3D).transform * rel_xf
			cur = cur.get_parent()
		glb_node.transform = rel_xf.affine_inverse()
	return true

func refresh_weapon_visual() -> void:
	if _player.combat == null or _player.weapon_mesh == null:
		return
	if _player._equipped_weapon_glb != null and is_instance_valid(_player._equipped_weapon_glb):
		_player._equipped_weapon_glb.queue_free()
		_player._equipped_weapon_glb = null
	if _player.combat.active_slot == 2 and _player.combat.has_any_weapon():
		var w: Dictionary = _player.combat.get_equipped_weapon()
		var weapon_name: String = String(w["name"])
		var asset_id: String = Asset3DSpecRegistry.find_asset_id_by_source_name(weapon_name)
		if asset_id.is_empty() and _player.combat.equipped_owned_weapon_pos >= 0 and _player.combat.equipped_owned_weapon_pos < _player.combat.owned_weapons.size():
			var entry: Dictionary = _player.combat.owned_weapons[_player.combat.equipped_owned_weapon_pos] as Dictionary
			asset_id = "wpn_%02d" % clampi(int(entry.get("index", 0)) + 1, 1, 54)
		if equip_glb_in_weapon_joint(asset_id):
			_player.weapon_mesh.visible = false
		else:
			_player.weapon_mesh.visible = true
			var profile: String = String(w.get("profile", "FORGED_STEEL_BLADE"))
			var weapon_type: String = String(w["type"])
			var dimensions: Vector3 = CombatMotionProfiles.get_weapon_dimensions(weapon_name, weapon_type)
			var weapon_box := BoxMesh.new()
			weapon_box.size = dimensions
			_player.weapon_mesh.mesh = weapon_box
			_player.weapon_mesh.position = Vector3(0.0, 0.0, -dimensions.z * 0.5 - 0.12)
			_player.weapon_mesh.material_override = GameCatalog.build_pbr_material(profile, _player.combat.get_equipped_weapon_rarity())
	elif _player.combat.active_slot == 3 and _player.combat.has_any_hook():
		var hook_type: int = 0
		if _player.combat.equipped_owned_hook_pos >= 0 and _player.combat.equipped_owned_hook_pos < _player.combat.owned_hooks.size():
			hook_type = int(_player.combat.owned_hooks[_player.combat.equipped_owned_hook_pos])
		var hook_id: String = "hook_%02d" % clampi(hook_type + 1, 1, 5)
		if equip_glb_in_weapon_joint(hook_id):
			_player.weapon_mesh.visible = false
		else:
			_player.weapon_mesh.visible = true
			var spec: Dictionary = _player.combat.get_equipped_hook_spec()
			var hook_box := BoxMesh.new()
			hook_box.size = Vector3(0.12, 0.12, 0.72)
			_player.weapon_mesh.mesh = hook_box
			_player.weapon_mesh.position = Vector3(0.0, 0.0, -0.48)
			var mat := StandardMaterial3D.new()
			mat.albedo_color = spec.get("color", Color.GRAY) as Color
			mat.metallic = 0.85
			mat.roughness = 0.3
			_player.weapon_mesh.material_override = mat
	elif _player.combat.active_slot == 4:
		_player.weapon_mesh.visible = true
		var arcane_box := BoxMesh.new()
		arcane_box.size = Vector3(0.10, 0.12, 1.18)
		_player.weapon_mesh.mesh = arcane_box
		_player.weapon_mesh.position = Vector3(0.0, 0.0, -0.70)
		_player.weapon_mesh.material_override = GameCatalog.build_pbr_material("ARCANE_CRYSTAL_AND_GOLD", GameCatalog.LootRarity.EPIC)
	else:
		_player.weapon_mesh.visible = false

	if _player.torso_mesh and _player.coat_mesh and _player.left_arm and _player.right_arm:
		var armored: bool = not _player.combat.equipped_armor.is_empty()
		var coat_col: Color = Color(_player.combat.equipped_armor.get("color", _player._base_coat_color)) if armored else _player._base_coat_color
		var coat_mat: StandardMaterial3D = _player._make_anime_mat(coat_col, 0.55 if armored else 0.66, 0.5, 0.25 if armored else 0.0)
		_player._restore_pre_haki_materials()
		for coat_part in [_player.torso_mesh, _player.chest_relief_mesh, _player.collar_mesh, _player.lapels_mesh, _player.coat_mesh, _player.left_arm, _player.right_arm, _player.left_forearm, _player.right_forearm]:
			if coat_part:
				coat_part.material_override = coat_mat
		if _player.lapels_mesh and _player._resolve_attire_archetype() in ["agbada", "isiagu", "haori"]:
			_player.lapels_mesh.material_override = _player._make_anime_mat(_player._base_accent_color, 0.40, 0.5, 0.40)
		rebuild_modular_armor(armored)
		_player.refresh_pathway_evolution_visuals(true)
		if _player.humanoid_rig != null:
			_player.humanoid_rig.refresh_armor_tint(_player.combat, _player.aura_haki)
		if _player.aura_haki and _player.aura_haki.armament_active:
			_player._refresh_armament_aura_visual(_player.aura_haki.armament_stage)

func rebuild_modular_armor(armored: bool) -> void:
	for node in _player._modular_armor_nodes:
		if is_instance_valid(node):
			node.queue_free()
	_player._modular_armor_nodes.clear()
	if not armored or _player.combat == null or _player.combat.equipped_armor.is_empty():
		return
	var arm_name: String = String(_player.combat.equipped_armor.get("name", ""))
	var armor_idx: int = 0
	for i in range(GameCatalog.ARMORS.size()):
		if String(GameCatalog.ARMORS[i].get("name", "")) == arm_name:
			armor_idx = i
			break
	var arm_id: String = "arm_%02d" % clampi(armor_idx + 1, 1, 14)
	var spec: Dictionary = Asset3DSpecRegistry.get_asset(arm_id)
	if spec.is_empty():
		return
	var zones: Dictionary = Model3DLoader._build_material_zones(spec)
	var pri_mat: Material = zones.get("primary") as Material
	var trim_mat: Material = zones.get("trim") as Material
	var em_mat: Material = zones.get("emissive") as Material
	var is_exotic: bool = armor_idx >= 11 or String(spec.get("subcategory", "")) == "Steampunk"

	var is_female: bool = (_player.body_type == "female")
	var shoulder_x: float = 0.85 if is_female else 1.0
	var waist_x: float = 0.86 if is_female else 1.0
	var hip_x: float = 0.94 if is_female else 1.0

	if _player.torso_mesh != null:
		var plate := MeshInstance3D.new()
		plate.name = "ModularArmor_Breastplate"
		var p_rings: Array = []
		if is_female:
			p_rings = [
				_player._superellipse_ring(-0.10, 0.165 * waist_x, 0.118, 2.4, 14, 0.008),
				_player._superellipse_ring(0.02, 0.196 * 0.92, 0.152, 2.5, 14, 0.022),
				_player._superellipse_ring(0.11, 0.175 * shoulder_x, 0.128, 2.4, 14, 0.010)
			]
		else:
			p_rings = [
				_player._superellipse_ring(-0.10, 0.165, 0.135, 2.5, 14),
				_player._superellipse_ring(0.02, 0.188, 0.150, 2.5, 14),
				_player._superellipse_ring(0.11, 0.175, 0.138, 2.4, 14)
			]
		plate.mesh = _player._build_indexed_loft_mesh(p_rings, true, true)
		plate.position = Vector3(0.0, -0.02, -0.012 if is_female else -0.015)
		plate.material_override = pri_mat
		_player.torso_mesh.add_child(plate)
		_player._modular_armor_nodes.append(plate)

		var gorget := MeshInstance3D.new()
		gorget.name = "ModularArmor_Gorget"
		var g_rings: Array = [
			_player._superellipse_ring(-0.025, 0.125 * shoulder_x, 0.115 * shoulder_x, 2.2, 12),
			_player._superellipse_ring(0.025, 0.105 * shoulder_x, 0.100 * shoulder_x, 2.2, 12)
		]
		gorget.mesh = _player._build_indexed_loft_mesh(g_rings, true, true)
		gorget.position = Vector3(0.0, 0.22, -0.010)
		gorget.material_override = em_mat if is_exotic else trim_mat
		_player.torso_mesh.add_child(gorget)
		_player._modular_armor_nodes.append(gorget)

	for pair in [[_player.left_shoulder, -1.0, "L"], [_player.right_shoulder, 1.0, "R"]]:
		var sh: Node3D = pair[0] as Node3D
		var sgn: float = float(pair[1])
		var tag: String = String(pair[2])
		if sh != null:
			var pauldron := MeshInstance3D.new()
			pauldron.name = "ModularArmor_Pauldron_%s" % tag
			pauldron.mesh = _player._build_mantle_pauldron_mesh(0.16 * shoulder_x, 0.08 * shoulder_x, 0.20 * shoulder_x)
			pauldron.position = Vector3(sgn * (0.014 if is_female else 0.02), 0.026 if is_female else 0.03, 0.0)
			pauldron.rotation_degrees.z = -sgn * 14.0
			pauldron.material_override = pri_mat
			sh.add_child(pauldron)
			_player._modular_armor_nodes.append(pauldron)

	for lpair in [[_player.left_leg, "L"], [_player.right_leg, "R"]]:
		var leg: Node3D = lpair[0] as Node3D
		var ltag: String = String(lpair[1])
		if leg != null:
			var greave := MeshInstance3D.new()
			greave.name = "ModularArmor_Greave_%s" % ltag
			var gr_rings: Array = [
				_player._superellipse_ring(-0.16, 0.068 * hip_x, 0.072 * hip_x, 2.3, 10),
				_player._superellipse_ring(0.0, 0.078 * hip_x, 0.082 * hip_x, 2.4, 10),
				_player._superellipse_ring(0.14, 0.084 * hip_x, 0.088 * hip_x, 2.4, 10)
			]
			greave.mesh = _player._build_indexed_loft_mesh(gr_rings, true, true)
			greave.position = Vector3(0.0, -0.36, -0.008)
			greave.material_override = pri_mat
			leg.add_child(greave)
			_player._modular_armor_nodes.append(greave)

			var knee := MeshInstance3D.new()
			knee.name = "ModularArmor_KneeCop_%s" % ltag
			knee.mesh = _player._build_mantle_pauldron_mesh(0.095 * hip_x, 0.052 * hip_x, 0.11 * hip_x)
			knee.position = Vector3(0.0, -0.20, -0.055 * hip_x)
			knee.material_override = trim_mat
			leg.add_child(knee)
			_player._modular_armor_nodes.append(knee)

func get_nearby_interactable() -> Dictionary:
	if _player.active_mount != null and is_instance_valid(_player.active_mount):
		return {"id": "mount_exit", "label": "Dismount %s" % _player.active_mount.species_name.replace("_", " ")}
	if not _player.active_vehicle.is_empty():
		return {"id": "vehicle_exit", "label": "Disembark %s" % _player.active_vehicle["name"]}
	if _player.world:
		for v in _player.world.vehicles:
			var n: Node3D = v["node"] as Node3D
			if is_instance_valid(n):
				var board_range: float = 9.0 if String(v["type"]) == "ship" else 5.5
				if _player.global_position.distance_to(n.global_position) <= board_range:
					var verb: String = "Board Ship" if String(v["type"]) == "ship" else "Drive"
					return {"id": "vehicle", "label": "%s (%s)" % [verb, v["name"]], "vehicle": v}
	if _player.get_tree() != null:
		for node in _player.get_tree().get_nodes_in_group("tamed_mounts"):
			if node is EnemyEntity:
				var e: EnemyEntity = node as EnemyEntity
				if _player.global_position.distance_to(e.global_position) <= 5.0:
					return {"id": "mount_ride", "label": "Ride %s" % e.species_name.replace("_", " "), "enemy": e}
		for node in _player.get_tree().get_nodes_in_group("enemies"):
			if node is EnemyEntity:
				var e: EnemyEntity = node as EnemyEntity
				if e.knocked_out_timer > 0.0 and e.tier != "Boss" and _player.global_position.distance_to(e.global_position) <= 5.2:
					return {"id": "mount_tame", "label": "Tame %s (1 Moonlight Herb)" % e.species_name.replace("_", " "), "enemy": e}
	if _player.teleport_system:
		for g in _player.teleport_system.waygates:
			if _player.global_position.distance_to(g["pos"] as Vector3) <= 5.5:
				return {"id": "waygate", "label": "Attune Waygate (%s)" % g["name"], "gate_id": g["id"]}
	for st in PlayerController.INTERACT_STATIONS:
		if _player.global_position.distance_to(st["pos"] as Vector3) <= float(st["range"]):
			return st
	if _player.world:
		var near_bed: Dictionary = _player.world.find_nearest_placed_of_type(_player.global_position, "bed", 4.5)
		if not near_bed.is_empty():
			return {"id": "camp_bed", "label": "Rest at Camp Bed & Set Respawn", "pos": near_bed["pos"]}
		for npc in _player.world.npcs:
			if _player.global_position.distance_to(npc["pos"] as Vector3) <= 4.2:
				return {"id": "npc", "label": "Talk to %s" % npc["name"], "npc_id": npc["id"]}
		for sh in _player.world.pathway_shrines:
			if _player.global_position.distance_to(sh["pos"] as Vector3) <= float(sh["range"]):
				return {"id": "shrine", "label": "Commune with %s" % sh["label"]}
		var near_ore: Dictionary = _player.world.find_nearest_mineable(_player.global_position, 4.5)
		if not near_ore.is_empty():
			return {"id": "mine_prop", "label": "Harvest %s (+%s)" % [near_ore["kind"], near_ore["material"]], "prop": near_ore}
	return {}

func handle_interact() -> void:
	var near: Dictionary = get_nearby_interactable()
	if near.is_empty():
		_player.status_message.emit("Walk closer to an NPC, Mount, Ore Vein, Bed, Ship, Car, Waygate, Shrine, or Craft Station [E / Square / X].")
		return
	var st_id: String = String(near["id"])
	match st_id:
		"npc":
			_interact_npc(near)
		"mount_exit":
			_player.exit_active_mount()
		"mount_tame":
			_interact_mount_tame(near)
		"mount_ride":
			_interact_mount_ride(near)
		"camp_bed":
			_interact_camp_bed(near)
		"mine_prop":
			harvest_nearest_resource()
		"vehicle_exit":
			_player.exit_active_vehicle()
		"vehicle":
			_interact_vehicle_board(near)
		"waygate":
			if _player.teleport_system:
				var res: Dictionary = _player.teleport_system.discover_waygate(String(near["gate_id"]), _player.progression)
				if bool(res.get("already", false)):
					_player.status_message.emit("Waygate [%s] ready — open Map [M] to Fast Travel!" % res["name"])
				else:
					_player.status_message.emit("WAYGATE IGNITED: %s! (+45 XP, +25g) Open [M] to Fast Travel!" % res["name"])
		"shrine":
			if _player.combat and _player.progression:
				var was_unawakened: bool = _player.progression.pathway == "Unawakened Mortal"
				_player.combat.awaken_random_pathway_from_shrine(_player.progression)
				if was_unawakened and _player.story_system:
					_player.story_system.set_stat_max("shrine", 1, _player.progression)
					_player.story_system.unlock_achievement("fate_sealed")
					if _player.dialogue_system and not _player.story_system.seen_cutscenes.has("awakening"):
						_player.story_system.seen_cutscenes["awakening"] = true
						_player.dialogue_system.play_cutscene("awakening")
		_:
			_player.interact_station_requested.emit(st_id)

func _interact_npc(near: Dictionary) -> void:
	if not (_player.dialogue_system and _player.story_system and _player.progression):
		return
	var npc_id: String = String(near["npc_id"])
	var fav_lbl: String = _player.story_system.get_favorability_label(_player.progression.race_name)
	var lines: Array = _player.dialogue_system.build_npc_dialogue(npc_id, _player.progression.race_name, fav_lbl, _player.story_system.neutral_banner_active, _player.progression.pathway)
	_player.dialogue_system.start_dialogue(npc_id, lines, false)
	_player.story_system.record_npc_talk(npc_id, _player.progression)
	if _player.aura_haki and npc_id == "npc_armament_tutor":
		var r: Dictionary = _player.aura_haki.unlock_armament(_player.progression, _player.creative_mode)
		_player.status_message.emit(String(r.get("message", "")))
	elif _player.aura_haki and npc_id == "npc_observation_tutor":
		var r: Dictionary = _player.aura_haki.unlock_observation(_player.progression, _player.creative_mode)
		_player.status_message.emit(String(r.get("message", "")))
		if _player.aura_haki.observation_unlocked:
			_player.story_system.set_stat_max("haki_obs", 1, _player.progression)

func _interact_mount_tame(near: Dictionary) -> void:
	var target_mob: Variant = near.get("enemy")
	if target_mob is EnemyEntity and is_instance_valid(target_mob):
		var mob: EnemyEntity = target_mob as EnemyEntity
		if not _player.creative_mode and _player.combat != null and not _player.combat.consume_material("Moonlight Herb", 1):
			_player.status_message.emit("Need 1 Moonlight Herb to tame an unconscious creature!")
			return
		mob.tame_creature()
		_player.active_mount = mob
		mob.is_mounted = true
		mob._update_label()
		_player.global_position = mob.global_position + Vector3(0.0, 0.85, 0.0)
		if _player.progression != null:
			_player.progression.add_xp(50)
			_player.progression.stats_changed.emit()
		_player.status_message.emit("TAMED & MOUNTED %s! (+50 XP, Shift = Sprint, [E] = Dismount)" % mob.species_name.replace("_", " "))

func _interact_mount_ride(near: Dictionary) -> void:
	var target_mob: Variant = near.get("enemy")
	if target_mob is EnemyEntity and is_instance_valid(target_mob):
		var mob: EnemyEntity = target_mob as EnemyEntity
		_player.active_mount = mob
		mob.is_mounted = true
		mob._update_label()
		_player.global_position = mob.global_position + Vector3(0.0, 0.85, 0.0)
		_player.status_message.emit("Mounted %s! (Shift = Sprint, [E] = Dismount)" % mob.species_name.replace("_", " "))

func _interact_camp_bed(near: Dictionary) -> void:
	var bpos: Vector3 = near.get("pos", _player.global_position) as Vector3
	_player.respawn_position = bpos + Vector3(0.0, 1.5, 0.0)
	if _player.progression != null:
		_player.progression.hp = _player.progression.max_hp
		_player.progression.stamina = _player.progression.max_stamina
		_player.progression.spirituality = _player.progression.max_spirituality
		_player.progression.stats_changed.emit()
	if _player.world != null:
		var hour_now: float = (_player.world.time_of_day_sec / WorldManager.DAY_CYCLE_SECONDS) * 24.0
		if hour_now >= 18.0 or hour_now < 6.0:
			_player.world.time_of_day_sec = WorldManager.DAY_CYCLE_SECONDS * 0.25
		_player.world.spawn_vfx_burst(bpos + Vector3(0, 0.8, 0), Color(0.45, 1.0, 0.65, 0.9), 1.0)
	_player.status_message.emit("Rested at Camp Bed! Full HP/Stamina/Spirit & Respawn Point set.")

func _interact_vehicle_board(near: Dictionary) -> void:
	_player.active_vehicle = near["vehicle"] as Dictionary
	var vnode: Node3D = _player.active_vehicle["node"] as Node3D
	if is_instance_valid(vnode):
		_player.global_position = vnode.global_position + Vector3(0, 1.4, 0)
	var is_ship: bool = String(_player.active_vehicle["type"]) == "ship"
	if _player.story_system:
		if is_ship:
			_player.story_system.complete_side_mission("sm_harbor", _player.progression)
			_player.story_system.unlock_achievement("sea_captain")
			_player.story_system.notify("ship", 1, _player.progression)
		else:
			_player.story_system.complete_side_mission("sm_steam_car", _player.progression)
			_player.story_system.unlock_achievement("road_baron")
			_player.story_system.notify("steam_car", 1, _player.progression)
	var mode_str: String = "Sailing" if is_ship else "Driving"
	_player.status_message.emit("%s %s! (Hold Shift for Turbo/Full Sail, Press E to disembark)" % [mode_str, _player.active_vehicle["name"]])

func toggle_build_mode(tool_name: String = "") -> String:
	var low: String = tool_name.to_lower().strip_edges()
	if low == "off":
		_player.build_mode_active = false
		return "Build & Terraform Mode: OFF."
	if not low.is_empty():
		var idx: int = PlayerController.BUILD_TOOLS.find(low)
		if idx < 0:
			return "Usage: /build <off|dig|raise|block|wall|torch|bed|portal>"
		_player.build_tool_index = idx
		_player.build_mode_active = true
	else:
		_player.build_mode_active = not _player.build_mode_active
	if _player.build_mode_active:
		return "Build Mode ON [%s] — [ / ] Switch Tool | LMB Apply | RMB Dismantle" % PlayerController.BUILD_TOOLS[_player.build_tool_index].to_upper()
	return "Build & Terraform Mode: OFF."

func cycle_build_tool(step: int) -> void:
	_player.build_tool_index = posmod(_player.build_tool_index + step, PlayerController.BUILD_TOOLS.size())
	_player.status_message.emit("Build Tool: [%s] (LMB Place/Sculpt | RMB Dismantle)" % PlayerController.BUILD_TOOLS[_player.build_tool_index].to_upper())

func get_build_target_pos() -> Vector3:
	if _player.camera != null:
		var hit: Dictionary = _player._raycast_from_camera(14.0)
		if not hit.is_empty():
			return hit["position"] as Vector3
	var p: Vector3 = _player.global_position + (-_player.transform.basis.z * 4.5)
	if _player.world != null:
		p.y = _player.world.get_terrain_height(p.x, p.z)
	return p

func apply_build_tool() -> void:
	if _player.world == null:
		return
	var tool: String = PlayerController.BUILD_TOOLS[_player.build_tool_index]
	var pos: Vector3 = get_build_target_pos()
	if tool == "dig" or tool == "raise":
		var delta_y: float = -1.2 if tool == "dig" else 1.2
		var touched: Array[Vector2i] = _player.world.sculpt_terrain(pos, 4.5, delta_y)
		if touched.is_empty():
			_player.status_message.emit("Cannot terraform inside Dawnlight Hub Plaza!")
		else:
			if _player.crossplay:
				_player._network_action_nonce += 1
				_player.crossplay.submit_authoritative_world_edit("terraform", pos, _player._network_action_nonce)
			if tool == "dig":
				_player.status_message.emit("Dug terrain crater (-1.2m across %d chunks)." % touched.size())
			else:
				_player.status_message.emit("Raised terrain mound (+1.2m across %d chunks)." % touched.size())
		return

	if not _player.creative_mode and _player.combat != null:
		match tool:
			"block":
				if not _player.combat.consume_material("Stone Block", 1):
					_player.status_message.emit("Need 1 Stone Block (Mine boulders/ores with [E] or /mine).")
					return
			"wall", "torch":
				if not _player.combat.consume_material("Hardwood", 1):
					_player.status_message.emit("Need 1 Hardwood (Chop pine trees with [E] or /mine).")
					return
			"bed":
				if not _player.combat.consume_material("Hardwood", 2):
					_player.status_message.emit("Need 2 Hardwood to craft & place a Camp Bed.")
					return
			"portal":
				if _player.combat.get_material("Spirit Crystal") < 1 or _player.combat.get_material("Astral Essence") < 1:
					_player.status_message.emit("Need 1 Spirit Crystal + 1 Astral Essence to construct an Astral Portal.")
					return
				_player.combat.consume_material("Spirit Crystal", 1)
				_player.combat.consume_material("Astral Essence", 1)

	var res: Dictionary = _player.world.place_structure(tool, pos, _player.rotation.y)
	if bool(res.get("ok", false)):
		if _player.crossplay:
			_player._network_action_nonce += 1
			_player.crossplay.submit_authoritative_world_edit("place", pos, _player._network_action_nonce)
		_player.swing_anim_timer = 0.22
		_player.status_message.emit("Placed persistent %s at (%.0f, %.0f, %.0f)!" % [tool.capitalize(), pos.x, pos.y, pos.z])

func dismantle_at_cursor() -> void:
	if _player.world == null:
		return
	var pos: Vector3 = get_build_target_pos()
	var res: Dictionary = _player.world.remove_nearest_placed_structure(pos, 6.0)
	if bool(res.get("ok", false)):
		if _player.crossplay:
			_player._network_action_nonce += 1
			_player.crossplay.submit_authoritative_world_edit("dismantle", pos, _player._network_action_nonce)
		var stype: String = String(res.get("type", "block"))
		if _player.combat != null:
			_player.combat.add_material("Stone Block" if stype == "block" else "Hardwood", 1)
		_player.status_message.emit("Dismantled %s (+1 material refunded)." % stype.capitalize())
	else:
		_player.status_message.emit("Aim within 6m of a placed structure to dismantle.")

func harvest_nearest_resource() -> Dictionary:
	if _player.world == null:
		return {"ok": false}
	var prop: Dictionary = _player.world.find_nearest_mineable(_player.global_position, 5.5)
	if prop.is_empty():
		return {"ok": false}
	var res: Dictionary = _player.world.harvest_prop(prop["coord"] as Vector2i, int(prop["idx"]))
	if bool(res.get("ok", false)):
		if _player.crossplay:
			_player._network_action_nonce += 1
			_player.crossplay.submit_authoritative_world_edit("mine", prop["pos"] as Vector3, _player._network_action_nonce)
		var mname: String = String(res.get("material", "Stone Block"))
		var qty: int = int(res.get("qty", 1))
		var gold: int = int(res.get("gold", 4))
		if _player.combat != null:
			_player.combat.add_material(mname, qty)
		if _player.progression != null:
			_player.progression.gold_pounds += gold
			_player.progression.add_xp(8)
			_player.progression.stats_changed.emit()
		_player.swing_anim_timer = 0.28
		_player.status_message.emit("Harvested %s (+%d %s, +%dg, +8 XP)" % [res["kind"], qty, mname, gold])
	return res

func update_build_preview() -> void:
	if not _player.build_mode_active or _player.world == null or _player.ui_blocking_input:
		if _player._build_preview_node != null and is_instance_valid(_player._build_preview_node):
			_player._build_preview_node.visible = false
		return
	if _player._build_preview_node == null or not is_instance_valid(_player._build_preview_node):
		var preview := MeshInstance3D.new()
		preview.name = "BuildCursorPreview"
		var bmesh := BoxMesh.new()
		bmesh.size = Vector3(2.0, 0.35, 2.0)
		preview.mesh = bmesh
		var pmat := StandardMaterial3D.new()
		pmat.albedo_color = Color(0.28, 0.92, 1.0, 0.42)
		pmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		pmat.emission_enabled = true
		pmat.emission = Color(0.28, 0.92, 1.0)
		pmat.emission_energy_multiplier = 1.4
		preview.material_override = pmat
		_player.world.add_child(preview)
		_player._build_preview_node = preview
	var pos: Vector3 = get_build_target_pos()
	var tool: String = PlayerController.BUILD_TOOLS[_player.build_tool_index]
	if tool in ["block", "wall"]:
		pos.x = roundf(pos.x * 0.5) * 2.0
		pos.z = roundf(pos.z * 0.5) * 2.0
		pos.y = maxf(_player.world.get_terrain_height(pos.x, pos.z), floorf(pos.y * 0.5) * 2.0)
	_player._build_preview_node.global_position = pos + Vector3(0.0, 0.2, 0.0)
	_player._build_preview_node.rotation.y = _player.rotation.y
	_player._build_preview_node.scale = Vector3(2.2, 1.0, 2.2) if tool in ["dig", "raise"] else Vector3.ONE
	_player._build_preview_node.visible = true

func toggle_torch() -> void:
	_player.torch_enabled = not _player.torch_enabled
	if _player.torch_light != null:
		_player.torch_light.visible = _player.torch_enabled
	if _player.torch_enabled and _player.story_system:
		_player.story_system.unlock_achievement("torchbearer")
		_player.story_system.set_stat_max("torch", 1, _player.progression)
	_player.status_message.emit("Handheld Torch: %s" % ("ON" if _player.torch_enabled else "OFF"))

func place_ping() -> void:
	place_holographic_ping()
	if _player.story_system:
		_player.story_system.unlock_achievement("cartographer_ping")
		_player.story_system.set_stat_max("ping", 1, _player.progression)

func place_holographic_ping() -> void:
	if _player.world == null:
		return
	var hit: Dictionary = _player._raycast_from_camera(140.0)
	var pos := Vector3.ZERO
	if not hit.is_empty():
		pos = hit["position"] as Vector3
	else:
		var fwd: Vector3 = -_player.transform.basis.z.normalized()
		pos = _player.global_position + fwd * 8.0
		pos.y = _player.world.get_terrain_height(pos.x, pos.z) + 0.2
	_player.world.spawn_holographic_ping(pos, "WAYPOINT")
	_player.status_message.emit("3D Holographic Ping placed!")
