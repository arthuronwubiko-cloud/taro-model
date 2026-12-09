extends SceneTree

## Dependency-free headless test runner (no GUT addon needed).
## Run from the project folder:
##   godot --headless --import            # first time only (builds the class_name cache)
##   godot --headless -s res://tests/run_tests.gd
## Exit code 0 = all passed, 1 = at least one failure.

const StoryScript := preload("res://scripts/systems/story_and_faction_system.gd")
const SkillScript := preload("res://scripts/systems/skill_tree_system.gd")
const ProgressionScript := preload("res://scripts/systems/progression_system.gd")
const CombatScript := preload("res://scripts/systems/combat_and_crafting.gd")
const TeleportScript := preload("res://scripts/systems/teleport_system.gd")
const EnemyScript := preload("res://scripts/entities/enemy_ai.gd")
const RacialScript := preload("res://scripts/systems/racial_abilities.gd")
const CatalogScript := preload("res://scripts/data/game_catalog.gd")
const PadScript := preload("res://scripts/systems/controller_config.gd")
const WorldScript := preload("res://scripts/world/world_manager.gd")
const RegionStoreScript := preload("res://scripts/world/chunk_region_store.gd")
const OptimizerScript := preload("res://scripts/core/low_spec_optimizer.gd")

var _failures := 0
var _passes := 0

func _initialize() -> void:
	_test_quest_counts()
	_test_every_quest_has_achievement_and_trigger()
	_test_full_campaign_simulation()
	_test_soft_gate()
	_test_story_save_round_trip()
	_test_skill_tree_undo_and_respec()
	_test_base_hp_is_100()
	_test_controller_config()
	_test_derived_pools_and_no_respec_exploit()
	_test_all_five_skill_tree_branches()
	_test_catalog_creatures_and_races()
	_test_progression_combat_teleport_save_round_trip()
	_test_endless_chunk_streaming_and_persistence()
	print("\n=== %d passed, %d failed ===" % [_passes, _failures])
	quit(1 if _failures > 0 else 0)

func _check(cond: bool, label: String) -> void:
	if cond:
		_passes += 1
	else:
		_failures += 1
		printerr("FAIL: " + label)

func _new_story() -> Node:
	var s: Node = StoryScript.new()
	s._build_campaign_quests_and_achievements()
	return s

func _count_prefix(s: Node, prefix: String) -> int:
	var n := 0
	for m in s.main_missions:
		if String(m["id"]).begins_with(prefix):
			n += 1
	return n

func _test_quest_counts() -> void:
	var s := _new_story()
	_check(_count_prefix(s, "act1_") == 40, "Act I has 40 main quests")
	_check(_count_prefix(s, "act2_") == 40, "Act II has 40 main quests")
	_check(s.side_quests.size() == 20, "20 side quests")
	s.free()

func _test_every_quest_has_achievement_and_trigger() -> void:
	var s := _new_story()
	for m in s.main_missions:
		var qid := String(m["id"])
		_check(s.achievements.has("ach_" + qid), "achievement for " + qid)
		_check(StoryScript.QUEST_TRIGGERS.has(qid), "trigger for " + qid)
	for q in s.side_quests:
		_check(s.achievements.has("ach_" + String(q["id"])), "achievement for " + String(q["id"]))
	s.free()

const _THRESHOLD_KEYS := ["level", "arm_stage", "skill_nodes", "keystones", "weapon", "shrine", "haki_obs", "haki_arm"]

func _satisfy(s: Node, qid: String) -> void:
	var trig: Array = StoryScript.QUEST_TRIGGERS[qid]
	var key := String(trig[0])
	var n := int(trig[1])
	if key.begins_with("visit:") or key in _THRESHOLD_KEYS:
		s.set_stat_max(key, n)
	else:
		s.notify(key, n)

func _test_full_campaign_simulation() -> void:
	var s := _new_story()
	for i in range(40):
		_satisfy(s, "act1_%02d" % (i + 1))
	_check(s.get_act1_completed_count() == 40, "Act I completes via triggers (got %d)" % s.get_act1_completed_count())
	_check(s.is_tinkertown_story_unlocked(), "Tinkertown unlocked after 40/40")
	for i in range(40):
		_satisfy(s, "act2_%02d" % (i + 1))
	_check(s.get_act2_completed_count() == 40, "Act II completes via triggers (got %d)" % s.get_act2_completed_count())
	_check(bool(s.achievements["ach_act2_40"]["unlocked"]), "final quest achievement unlocked")
	s.free()

func _test_soft_gate() -> void:
	var s := _new_story()
	# Doing an Act II objective during Act I must not complete Act II quests.
	s.notify("talk:npc_orin", 1)
	s.notify("forge", 5)
	_check(s.get_act2_completed_count() == 0, "Act II soft-gated during Act I")
	s.free()

func _test_story_save_round_trip() -> void:
	var s := _new_story()
	for i in range(5):
		_satisfy(s, "act1_%02d" % (i + 1))
	s.unlock_achievement("first_blood")
	var d: Dictionary = s.to_save_dict()
	var t := _new_story()
	t.from_save_dict(d)
	_check(t.get_act1_completed_count() == s.get_act1_completed_count(), "save round-trip keeps quest progress")
	_check(bool(t.achievements["first_blood"]["unlocked"]), "save round-trip keeps achievements")
	_check(int(t.get_stat("torch")) == int(s.get_stat("torch")), "save round-trip keeps stats")
	s.free()
	t.free()

func _test_skill_tree_undo_and_respec() -> void:
	var st: Node = SkillScript.new()
	st.skill_points = 10
	_check(bool(st.unlock_node("c_root")["ok"]), "unlock root node")
	_check(bool(st.unlock_node("c_heavy")["ok"]), "unlock tier-2 node")
	_check(not bool(st.unlock_node("c_key_titan")["ok"]), "keystone blocked without prerequisites")
	_check(not st.is_leaf_node("c_root"), "root with children is not a leaf (anti-orphan)")
	_check(bool(st.refund_leaf_node("c_heavy", null, true)["ok"]), "free leaf refund")
	_check(bool(st.respec_all(null, true)["ok"]), "free full respec")
	_check(st.skill_points == 10 and st.unlocked_nodes.is_empty(), "respec refunds every point")
	st.free()

func _test_controller_config() -> void:
	# Radial deadzone: inside -> zero, edge -> full, no jump at the boundary.
	_check(PadScript.apply_radial_deadzone(Vector2(0.05, 0.0), 0.1, 0.95) == Vector2.ZERO, "stick inside deadzone reads zero")
	_check(is_equal_approx(PadScript.apply_radial_deadzone(Vector2(1.0, 0.0), 0.1, 0.95).length(), 1.0), "full tilt reaches 1.0 past outer deadzone")
	_check(PadScript.apply_radial_deadzone(Vector2(0.11, 0.0), 0.1, 0.95).length() < 0.02, "deadzone exit is rescaled (no jump)")
	_check(PadScript.apply_response_curve(Vector2(0.3, 0.0), "Exponential").length() < 0.3, "exponential curve softens small inputs")
	_check(is_equal_approx(PadScript.apply_response_curve(Vector2(0.3, 0.0), "Linear").length(), 0.3), "linear curve is 1:1")
	# Remapping: swapping keeps every action bound, reserved buttons are refused.
	var b: Dictionary = PadScript.default_bindings()
	_check(int(b["jump"]) == int(JOY_BUTTON_A) and int(b["interact"]) == int(JOY_BUTTON_X), "default layout: A jump, X interact")
	var r: Dictionary = PadScript.rebind(b, "jump", int(JOY_BUTTON_X))
	_check(int(r["jump"]) == int(JOY_BUTTON_X) and int(r["interact"]) == int(JOY_BUTTON_A), "rebinding to a used button swaps the two actions")
	var r2: Dictionary = PadScript.rebind(b, "jump", int(JOY_BUTTON_START))
	_check(int(r2["jump"]) == int(JOY_BUTTON_A), "Start stays reserved for the menu")
	_check(int(PadScript.preset_bindings("Tactical")["crouch"]) == int(JOY_BUTTON_RIGHT_STICK), "Tactical preset puts crouch on R3")
	_check(int(PadScript.preset_bindings("Souls-like")["dash"]) == int(JOY_BUTTON_B), "Souls-like preset rolls on B/Circle")
	var clean: Dictionary = PadScript.sanitize_bindings({"jump": int(JOY_BUTTON_START), "bogus": 3})
	_check(int(clean["jump"]) == PadScript.UNBOUND and not clean.has("bogus") and clean.size() == PadScript.ACTIONS.size(), "loaded bindings are sanitized")
	_check(PadScript.detect_prompt_style("DualSense Wireless Controller") == "PlayStation", "DualSense -> PlayStation prompts")
	_check(PadScript.detect_prompt_style("Nintendo Switch Pro Controller") == "Nintendo", "Switch Pro -> Nintendo prompts")
	_check(PadScript.button_name(int(JOY_BUTTON_A), "PlayStation") == "Cross", "PlayStation glyph names")

func _test_base_hp_is_100() -> void:
	var p: Node = ProgressionScript.new()
	p.recompute_derived_pools()
	_check(is_equal_approx(p.max_hp, 100.0), "fresh Level 1 Human starts at exactly 100 Max HP (got %.1f)" % p.max_hp)
	_check(is_equal_approx(p.hp, 100.0), "fresh character spawns at full 100 HP")
	p.sync_race_bonuses("Dragonborn")
	_check(is_equal_approx(p.max_hp, 135.0), "Dragonborn race bonus is +35% of the 100 baseline")
	p.sync_race_bonuses("Human")
	p.add_xp(p.get_xp_for_next_level())
	_check(p.level == 2 and is_equal_approx(p.max_hp, 105.0), "each level adds +5 Max HP")
	p.free()

func _test_derived_pools_and_no_respec_exploit() -> void:
	var p: Node = ProgressionScript.new()
	var st: Node = SkillScript.new()
	var cmb: Node = CombatScript.new()
	var base_hp: float = p.max_hp
	var base_sp: float = p.max_spirituality
	st.skill_points = 20
	_check(bool(st.unlock_node("p_root", p)["ok"]), "unlock p_root for +25 max spirituality")
	_check(bool(st.unlock_node("a_root", p)["ok"]), "unlock a_root")
	_check(bool(st.unlock_node("a_arm_power", p)["ok"]), "unlock a_arm_power")
	_check(bool(st.unlock_node("a_armor_mast", p)["ok"]), "unlock a_armor_mast for +40 max HP")
	_check(is_equal_approx(p.max_hp, base_hp + 40.0), "a_armor_mast grants +40 max_hp")
	_check(is_equal_approx(p.max_spirituality, base_sp + 25.0), "p_root grants +25 max_spirituality")
	for _i in range(5):
		if not st.has_skill("p_root"):
			st.unlock_node("p_root", p)
		st.respec_all(p, true)
	_check(is_equal_approx(p.max_hp, base_hp), "repeated respec does not drift max_hp")
	_check(is_equal_approx(p.max_spirituality, base_sp), "repeated respec does not drift max_spirituality")
	var arm_bonus := float(CatalogScript.ARMORS[0]["hp_bonus"])
	cmb.equip_armor(0, p)
	_check(is_equal_approx(p.max_hp, base_hp + arm_bonus), "armor updates derived max_hp declaratively")
	p.free()
	st.free()
	cmb.free()

func _test_all_five_skill_tree_branches() -> void:
	var st: Node = SkillScript.new()
	var p: Node = ProgressionScript.new()
	_check(SkillScript.NODES.size() == 45, "skill tree contains all 45 nodes")
	for b in SkillScript.BRANCH_ORDER:
		_check(st.get_branch_nodes(b).size() == 9, "branch %s has 9 nodes" % b)
	st.skill_points = 100
	for tier_n in [1, 2, 3, 4]:
		for nid in SkillScript.NODES.keys():
			if int(SkillScript.NODES[nid]["tier"]) == tier_n:
				_check(bool(st.unlock_node(String(nid), p)["ok"]), "unlock skill node " + String(nid))
	_check(st.unlocked_nodes.size() == 45, "all 45 nodes unlocked cleanly")
	_check(st.get_melee_damage_mult() > 1.0, "combat melee damage multiplier active")
	_check(st.has_juggernaut_shockwave(), "combat keystone Juggernaut active")
	_check(st.get_grapple_range_mult() > 1.0, "grapple range multiplier active")
	_check(st.can_unawakened_blink(), "waypoint Astral Blink Art active")
	_check(st.has_void_blink_nova(), "waypoint keystone Rift Lord active")
	_check(st.has_ritual_savant(), "arcane Ritual Savant active")
	_check(st.get_obs_bonus_dodges() == 3, "aura Observation dodges +3 across Sixth Sense & Instinct Sage")
	p.free()
	st.free()

func _test_catalog_creatures_and_races() -> void:
	_check(EnemyScript.SPECIES_CATALOG.size() == 30, "30 unique creatures in SPECIES_CATALOG")
	_check(CatalogScript.ARCANE_PATHWAYS.size() == 31, "30 Arcane Paths + Unawakened Mortal")
	_check(CatalogScript.ARMORS.size() == 14, "14 armor sets in catalog")
	_check(CatalogScript.WEAPONS.size() == 54, "54 weapons (including gauntlets & claws) in catalog")
	for r in CatalogScript.RACE_WEIGHTS:
		var rname := String(r["name"])
		var has_map: bool = RacialScript.DISPLAY_RACE_TO_ID.has(rname)
		_check(has_map, "race %s maps in RacialAbilityController" % rname)
		if has_map:
			var rid: String = RacialScript.DISPLAY_RACE_TO_ID[rname]
			_check(RacialScript.RACE_SIGNATURE_ABILITIES.has(rid), "race %s has signature ability" % rname)

func _test_progression_combat_teleport_save_round_trip() -> void:
	var p1: Node = ProgressionScript.new()
	p1.level = 12
	p1.race_name = "Dragonborn"
	p1.sync_race_bonuses("Dragonborn")
	p1.pathway = "Solar Herald"
	p1.sequence_rank = 6
	p1.gold_pounds = 420
	p1.alchemy_spirit_bonus = 25.0
	p1.recompute_derived_pools()
	var cmb1: Node = CombatScript.new()
	cmb1.acquire_weapon(2, CatalogScript.LootRarity.EPIC)
	cmb1.acquire_hook(1)
	cmb1.equip_armor(2, p1)
	cmb1.active_slot = 2
	var tp1: Node = TeleportScript.new()
	tp1.register_waygate("hub", "Dawnlight Hub", Vector3.ZERO, true, null)
	tp1.register_waygate("tinkertown", "Tinkertown", Vector3(68, 0, 54), false, null)
	tp1.discover_waygate("tinkertown", p1)
	tp1.place_personal_anchor(Vector3(10, 2, 10), "Dawnlight", null)

	var p_dict: Dictionary = p1.to_save_dict()
	var c_dict: Dictionary = cmb1.to_save_dict()
	var tp_dict: Dictionary = tp1.to_save_dict()

	var p2: Node = ProgressionScript.new()
	p2.from_save_dict(p_dict)
	var cmb2: Node = CombatScript.new()
	cmb2.from_save_dict(c_dict)
	cmb2.sync_armor_bonus(p2)
	var tp2: Node = TeleportScript.new()
	tp2.register_waygate("hub", "Dawnlight Hub", Vector3.ZERO, true, null)
	tp2.register_waygate("tinkertown", "Tinkertown", Vector3(68, 0, 54), false, null)
	tp2.from_save_dict(tp_dict, null)

	_check(p2.level == 12 and p2.race_name == "Dragonborn" and p2.pathway == "Solar Herald", "progression save round-trip restores level/race/pathway")
	_check(is_equal_approx(p2.max_hp, p1.max_hp) and is_equal_approx(p2.max_spirituality, p1.max_spirituality), "progression round-trip restores derived pools")
	_check(cmb2.has_any_weapon() and cmb2.has_any_hook() and cmb2.active_slot == 2, "combat round-trip restores weapon/hook/slot")
	_check(bool(tp2.waygates[1]["unlocked"]) and tp2.personal_anchors.size() == 1, "teleport round-trip restores waygates and personal anchors")

	for a in tp1.personal_anchors:
		if is_instance_valid(a.get("node")):
			a["node"].free()
	for a in tp2.personal_anchors:
		if is_instance_valid(a.get("node")):
			a["node"].free()
	tp1.free()
	tp2.free()
	cmb1.free()
	cmb2.free()
	p1.free()
	p2.free()

func _cleanup_test_dir(path: String) -> void:
	var da := DirAccess.open(path)
	if da == null:
		return
	da.list_dir_begin()
	var fn := da.get_next()
	while not fn.is_empty():
		if not da.current_is_dir():
			da.remove(fn)
		fn = da.get_next()
	da.list_dir_end()
	DirAccess.remove_absolute(path)

func _vertex_map_from_chunk(chunk_node: Node) -> Dictionary:
	var out: Dictionary = {}
	for ch in chunk_node.get_children():
		if ch is MeshInstance3D:
			var mi := ch as MeshInstance3D
			if mi.mesh is ArrayMesh:
				var arrs := (mi.mesh as ArrayMesh).surface_get_arrays(0)
				var verts: PackedVector3Array = arrs[Mesh.ARRAY_VERTEX]
				var norms: PackedVector3Array = arrs[Mesh.ARRAY_NORMAL]
				for i in range(verts.size()):
					var v := verts[i]
					var key := "%.2f,%.2f" % [v.x, v.z]
					out[key] = [v.y, norms[i]]
				break
	return out

func _test_endless_chunk_streaming_and_persistence() -> void:
	var test_dir := "user://test_chunk_regions_verify"
	_cleanup_test_dir(test_dir)

	# 1. Seeded determinism vs variation
	var opt: Node = OptimizerScript.new()
	var w1: Node = WorldScript.new()
	root.add_child(opt)
	root.add_child(w1)
	w1.world_seed = 11111
	w1.region_store = RegionStoreScript.new()
	w1.region_store.configure(11111, "test", test_dir + "_w1")
	w1._init_noise_generators(11111)
	w1._ensure_shared_chunk_resources()

	var w2: Node = WorldScript.new()
	w2._init_noise_generators(11111)
	_check(is_equal_approx(w1.get_terrain_height(420.0, -310.0), w2.get_terrain_height(420.0, -310.0)), "same world seed produces identical outer height")
	_check(w1.get_biome_at(420.0, -310.0) == w2.get_biome_at(420.0, -310.0), "same world seed produces identical outer biome")
	w2._init_noise_generators(99999)
	_check(absf(w1.get_terrain_height(420.0, -310.0) - w2.get_terrain_height(420.0, -310.0)) > 0.05, "different seed alters procedural terrain outside hub")
	_check(is_equal_approx(w1.get_terrain_height(10.0, 5.0), 0.0) and is_equal_approx(w2.get_terrain_height(10.0, 5.0), 0.0), "Dawnlight Hub Plaza stays flat across seeds")
	w2.free()

	# 2. Seamless border stitching (unmodified AND sculpted across chunk border x = 288.0)
	w1.optimizer = opt
	w1._build_chunk_mesh(Vector2i(11, 1))
	w1._build_chunk_mesh(Vector2i(12, 1))
	w1._build_chunk_mesh(Vector2i(11, 2))
	var m_left := _vertex_map_from_chunk(w1.chunk_nodes[Vector2i(11, 1)])
	var m_right := _vertex_map_from_chunk(w1.chunk_nodes[Vector2i(12, 1)])
	var m_south := _vertex_map_from_chunk(w1.chunk_nodes[Vector2i(11, 2)])
	var seam_ok := true
	for k_raw in m_left.keys():
		var k := String(k_raw)
		if m_right.has(k):
			var a: Array = m_left[k] as Array
			var b: Array = m_right[k] as Array
			if absf(float(a[0]) - float(b[0])) > 0.001 or (a[1] as Vector3).dot(b[1] as Vector3) < 0.9999:
				seam_ok = false
		if m_south.has(k):
			var a2: Array = m_left[k] as Array
			var b2: Array = m_south[k] as Array
			if absf(float(a2[0]) - float(b2[0])) > 0.001 or (a2[1] as Vector3).dot(b2[1] as Vector3) < 0.9999:
				seam_ok = false
	_check(seam_ok, "adjacent chunk borders match height and analytic normal seamlessly")

	var border_h_before: float = float(w1.get_terrain_height(288.0, 36.0))
	var affected: Array = w1.sculpt_terrain(Vector3(288.0, 0.0, 36.0), 6.0, -3.0)
	_check(affected.has(Vector2i(11, 1)) and affected.has(Vector2i(12, 1)), "sculpting on border invalidates and rebuilds both neighbor chunks")
	_check(float(w1.get_terrain_height(288.0, 36.0)) < border_h_before - 2.0, "terrain sculpt reduces elevation smoothly")
	m_left = _vertex_map_from_chunk(w1.chunk_nodes[Vector2i(11, 1)])
	m_right = _vertex_map_from_chunk(w1.chunk_nodes[Vector2i(12, 1)])
	var sculpted_seam_ok := m_left.has("288.00,36.00") and m_right.has("288.00,36.00")
	if sculpted_seam_ok:
		var va: Array = m_left["288.00,36.00"] as Array
		var vb: Array = m_right["288.00,36.00"] as Array
		sculpted_seam_ok = absf(float(va[0]) - float(vb[0])) < 0.001 and (va[1] as Vector3).dot(vb[1] as Vector3) > 0.9999
	_check(sculpted_seam_ok, "sculpted terrain across chunk boundary maintains exact edge continuity")

	# 3. Priority streaming, frame throttle, distance LRU eviction, Warm Mesh Cache
	opt.is_8gb_hdd_profile_active = true
	opt.max_chunk_builds_per_frame = 1
	opt.custom_max_chunks = 9
	var cands: Array[Vector2i] = []
	for dx in range(-3, 4):
		for dz in range(-3, 4):
			cands.append(Vector2i(dx, dz))
	opt.active_chunk_ring.clear()
	opt.queue_chunks_prioritized(cands, Vector2i(0, 0), Vector2(1.0, 0.0))
	_check(opt.pending_chunk_queue[0] == Vector2i(0, 0), "priority queue places under-player chunk first")
	_check(opt.pending_chunk_queue.find(Vector2i(2, 0)) < opt.pending_chunk_queue.find(Vector2i(-2, 0)), "priority queue ranks camera-forward chunks ahead of rear chunks")

	var built_coords: Array[Vector2i] = []
	opt.process_hdd_budgeted_chunk_queue(func(c: Vector2i): built_coords.append(c))
	_check(built_coords.size() == 1, "8GB HDD frame budget builds strictly 1 chunk per frame")
	for _step in range(15):
		opt.process_hdd_budgeted_chunk_queue(func(c: Vector2i): built_coords.append(c))
	_check(opt.active_chunk_ring.size() <= 9, "LRU eviction caps active chunks to memory budget (<= 9)")
	_check(opt.active_chunk_ring.has(Vector2i(0, 0)), "distance-aware eviction keeps focus chunk resident")

	# Warm cache hit test on revisit
	var clean_coord := Vector2i(20, 20)
	w1._build_chunk_mesh(clean_coord)
	var cached_before := w1._warm_mesh_cache.get(clean_coord, {}) as Dictionary
	var mesh_before = cached_before.get("mesh")
	if w1.chunk_nodes.has(clean_coord):
		(w1.chunk_nodes[clean_coord] as Node).free()
		w1.chunk_nodes.erase(clean_coord)
	w1._build_chunk_mesh(clean_coord)
	var rebuilt_mesh: ArrayMesh = null
	for ch in (w1.chunk_nodes[clean_coord] as Node).get_children():
		if ch is MeshInstance3D:
			rebuilt_mesh = (ch as MeshInstance3D).mesh as ArrayMesh
			break
	_check(mesh_before != null and rebuilt_mesh == mesh_before, "revisiting clean chunk reuses cached ArrayMesh from warm cache")

	# 4. ZSTD RegionStore persistence round-trip
	var rs1 = RegionStoreScript.new()
	rs1.configure(777, "default", test_dir)
	_check(rs1.region_of(Vector2i(17, -1)) == Vector2i(1, -1), "region_of maps negative and >=16 coordinates to 16x16 batches")
	rs1.mark_chunk_visited(Vector2i(2, 3), Color(0.2, 0.6, 0.4))
	rs1.mark_prop_cleared(Vector2i(2, 3), 1)
	rs1.add_placed_object(Vector2i(2, 3), {"id": "torch_1", "type": "torch", "pos": [52.0, 2.0, 76.0], "rot_y": 0.0, "label": "Torch"})
	rs1.add_placed_object(Vector2i(2, 3), {"id": "bed_1", "type": "bed", "pos": [54.0, 2.0, 78.0], "rot_y": 0.0, "label": "Bed"})
	rs1.add_placed_object(Vector2i(2, 3), {"id": "portal_1", "type": "portal", "pos": [56.0, 2.0, 80.0], "rot_y": 0.0, "label": "Portal"})
	rs1.apply_height_brush(Vector3(52.0, 0.0, 76.0), 6.0, -2.0, 24.0)
	_check(rs1.get_dirty_region_count() >= 1, "ChunkRegionStore tracks dirty regions cleanly")
	var flushed: int = int(rs1.flush_all_dirty())
	_check(flushed >= 1 and FileAccess.file_exists(rs1.get_region_file_path(Vector2i(0, 0))), "ZSTD region file written to disk on flush")

	var rs2 = RegionStoreScript.new()
	rs2.configure(777, "default", test_dir)
	_check(rs2.is_chunk_visited(Vector2i(2, 3)), "reloaded region store restores visited fog-of-war chunk")
	_check(absf(rs2.get_explored_color(Vector2i(2, 3)).g - 0.6) < 0.02, "reloaded fog-of-war map color matches")
	_check(rs2.is_prop_cleared(Vector2i(2, 3), 1) and not rs2.is_prop_cleared(Vector2i(2, 3), 2), "reloaded chunk preserves mined/cleared prop indices")
	_check(rs2.get_placed_objects(Vector2i(2, 3)).size() == 3, "reloaded chunk restores placed torch, bed, and portal")
	_check(rs2.get_all_placed_of_type("bed").size() == 1 and rs2.get_all_placed_of_type("portal").size() == 1, "fog index exposes placed beds and portals even when unloaded")
	_check(absf(rs2.sample_height_delta(52.0, 76.0) - rs1.sample_height_delta(52.0, 76.0)) < 0.001, "reloaded region store restores sculpted height delta")
	_check(not rs2.is_chunk_visited(Vector2i(40, -19)) and rs2.get_chunk_record(Vector2i(40, -19)).is_empty(), "unvisited chunk starts fresh with empty delta")

	root.remove_child(w1)
	root.remove_child(opt)
	w1.free()
	opt.free()
	_cleanup_test_dir(test_dir)
	_cleanup_test_dir(test_dir + "_w1")
