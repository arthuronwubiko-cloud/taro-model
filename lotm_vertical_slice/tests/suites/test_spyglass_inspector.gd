extends TarosTestSuite

const SpyglassInspectorScript := preload("res://scripts/systems/spyglass_inspector.gd")
const SpyglassOverlayScript := preload("res://scripts/ui/spyglass_overlay.gd")
const CreatureStorageScript := preload("res://scripts/systems/creature_storage_system.gd")
const BoatControllerScript := preload("res://scripts/entities/boat_controller.gd")

var inspector: Node = null
var overlay: Control = null


class MockCreatureNode extends Node:
	var species_name: String = "Thorn_Raptor"
	var creature_class: String = "Beast"
	var tier: String = "Small"
	var archetype: String = "raptor"
	var temperament: String = "Aggressive"
	var wild_level: int = 24
	var hp: float = 165.0
	var max_hp: float = 220.0
	var shield_hp: float = 0.0
	var max_shield: float = 0.0
	var torpor: float = 45.0
	var max_torpor: float = 100.0
	var attack_damage: float = 18.0
	var move_speed: float = 6.4
	var special_drop: String = "Raptor Talon"
	var taming_method: String = "torpor_knockout"
	var is_tamed: bool = false
	var tamed: bool = false
	var traits: Array = ["Swiftfoot"]
	var boss_phase: int = 1

	func get_taming_method() -> String:
		return taming_method


class MockHookCreature extends Node:
	func get_spyglass_stats() -> Dictionary:
		return {
			"kind": "creature",
			"name": "Alpha Taros Rex",
			"species_name": "Alpha_Taros_Rex",
			"level": 90,
			"creature_class": "Dragon",
			"tier": "Boss",
			"archetype": "Tyrant",
			"temperament": "Alpha",
			"is_boss": true,
			"boss_phase": 2,
			"hp": 4200.0,
			"max_hp": 5000.0,
			"torpor": 0.0,
			"max_torpor": 1000.0,
			"taming_method": "duel_shield_break",
			"stat_points": {"hp": 48, "atk": 36, "def": 28, "spd": 19},
			"elemental_weakness": "Frost / Piercing",
			"drops": ["Dragon Scale", "Alpha Crown Fang"],
			"traits": ["Ironclad", "Ferocious"],
		}


func suite_name() -> String:
	return "spyglass_inspector"


func before_each() -> void:
	inspector = track_node(SpyglassInspectorScript.new())
	overlay = track_node(SpyglassOverlayScript.new())
	overlay.bind_inspector(inspector)


func test_hotkey_conflict_free_and_no_v_or_t_collision() -> void:
	assert_false(SpyglassInspectorScript.is_spyglass_key(KEY_V), "must NOT hijack KEY_V (racial ability)")
	assert_false(SpyglassInspectorScript.is_spyglass_key(KEY_T), "must NOT hijack KEY_T (torch toggle)")
	assert_true(SpyglassInspectorScript.is_spyglass_key(KEY_F4), "KEY_F4 toggles Arcane Spyglass")
	assert_true(SpyglassInspectorScript.is_spyglass_key(KEY_PERIOD), "KEY_PERIOD is conflict-free alt toggle")


func test_toggle_and_gentle_fov_zoom() -> void:
	var cam := track_node(Camera3D.new())
	cam.fov = 75.0
	assert_false(bool(inspector.is_active), "starts inactive")
	assert_false(overlay.visible, "overlay hidden while inactive")

	assert_true(inspector.toggle(cam), "toggle enables spyglass")
	assert_true(overlay.visible, "overlay becomes visible when active")
	assert_true(cam.fov < 75.0 and cam.fov >= 42.0, "gentle FOV zoom applied when active")

	assert_false(inspector.toggle(cam), "second toggle disables spyglass")
	assert_false(overlay.visible, "overlay hides when closed")
	assert_approx(cam.fov, 75.0, 0.01, "camera FOV restored on close")


func test_mouse_transparent_overlay() -> void:
	assert_eq(overlay.mouse_filter, Control.MOUSE_FILTER_IGNORE, "overlay never blocks mouse input")


func test_creature_inspection_fallback_and_hook() -> void:
	inspector.set_active(true)
	var mock := track_node(MockCreatureNode.new())
	var info: Dictionary = inspector.inspect_node(mock)
	assert_eq(String(info.get("kind", "")), "creature", "classifies MockCreatureNode as creature")
	assert_eq(int(info.get("level", 0)), 24, "preserves creature level")
	assert_approx(float(info.get("hp", 0.0)), 165.0, 0.01, "preserves current HP")
	assert_approx(float(info.get("torpor_pct", 0.0)), 45.0, 0.01, "computes exact torpor %")
	assert_eq(String(info.get("taming_method_label", "")), "Torpor Knockout", "formats taming method")
	assert_true((info.get("drops", []) as Array).has("Raptor Talon"), "includes special drop in summary")

	var summary: Dictionary = overlay.get_displayed_summary()
	assert_true(bool(summary.get("card_visible", false)), "stat card visible on target")
	assert_true(String(summary.get("title", "")).contains("Lv.24"), "overlay title shows level")
	assert_true(String(summary.get("taming_method", "")).contains("Torpor Knockout"), "overlay shows taming method")

	# Now test explicit get_spyglass_stats() hook for a Boss
	var boss := track_node(MockHookCreature.new())
	var binfo: Dictionary = inspector.inspect_node(boss)
	assert_true(bool(binfo.get("is_boss", false)), "identifies boss tag")
	assert_eq(String(binfo.get("taming_method_label", "")), "Duel Shield-Break", "formats boss taming method")
	var bsummary: Dictionary = overlay.get_displayed_summary()
	assert_true(String(bsummary.get("kind_badge", "")).contains("BOSS"), "overlay badge shows BOSS")
	assert_true(String(bsummary.get("weakness_text", "")).contains("Frost"), "overlay shows elemental weakness")


func test_all_four_taming_method_labels() -> void:
	assert_eq(SpyglassInspectorScript.format_taming_method("passive_offering"), "Passive Offering", "passive_offering")
	assert_eq(SpyglassInspectorScript.format_taming_method("torpor_knockout"), "Torpor Knockout", "torpor_knockout")
	assert_eq(SpyglassInspectorScript.format_taming_method("duel_shield_break"), "Duel Shield-Break", "duel_shield_break")
	assert_eq(SpyglassInspectorScript.format_taming_method("sky_bait_lure"), "Sky-Bait Lure", "sky_bait_lure")


func test_egg_and_soul_orb_inspection_with_storage_system() -> void:
	var storage := track_node(CreatureStorageScript.new())
	inspector.creature_storage = storage
	inspector.set_active(true)

	var p1 := track_node(MockCreatureNode.new())
	p1.tamed = true
	p1.is_tamed = true
	var p2 := track_node(MockCreatureNode.new())
	p2.tamed = true
	p2.is_tamed = true
	var c1: Dictionary = storage.capture_tamed_creature(p1, "Vesper")
	var c2: Dictionary = storage.capture_tamed_creature(p2, "Cinder")
	assert_true(bool(c1.get("ok", false)) and bool(c2.get("ok", false)), "captured two tamed creatures")

	var orb_node := track_node(Node.new())
	orb_node.set_meta("orb_id", String(c1["orb_id"]))
	var oinfo: Dictionary = inspector.inspect_node(orb_node)
	assert_eq(String(oinfo.get("kind", "")), "soul_orb", "classifies soul orb")
	assert_eq(String(oinfo.get("name", "")), "Vesper", "preserves custom name")
	assert_approx(float(oinfo.get("cryo_sickness", -1.0)), 0.0, 0.001, "zero cryo-sickness reported")

	var pair_res: Dictionary = storage.pair_for_breeding(String(c1["orb_id"]), String(c2["orb_id"]), 100.0)
	assert_true(bool(pair_res.get("ok", false)), "paired for breeding")
	storage.tick_eggs(40.0)
	var egg_node := track_node(Node.new())
	egg_node.set_meta("egg_id", String(pair_res["egg_id"]))
	var einfo: Dictionary = inspector.inspect_node(egg_node)
	assert_eq(String(einfo.get("kind", "")), "egg", "classifies egg")
	assert_approx(float(einfo.get("incubation_pct", 0.0)), 40.0, 0.5, "reports incubation %")
	assert_true(overlay.get_displayed_summary().get("hp_text", "").contains("40%"), "overlay shows incubation %")


func test_boat_workstation_and_ore_vein_inspection() -> void:
	inspector.set_active(true)

	# Boat
	var boat := track_node(BoatControllerScript.new())
	boat.configure("b_01", "Dawnrunner", "sloop")
	boat.hp = 150
	var binfo: Dictionary = inspector.inspect_node(boat)
	assert_eq(String(binfo.get("kind", "")), "boat", "classifies BoatController")
	assert_eq(String(binfo.get("name", "")), "Dawnrunner", "reads boat display name")
	assert_true(String(overlay.get_displayed_summary().get("hp_text", "")).contains("150"), "overlay shows hull HP")

	# Workstation with PIN lock & storage
	var ws := track_node(Node3D.new())
	ws.name = "Iron_Forge_Node"
	ws.set_meta("station_uid", "ws_001")
	ws.set_meta("display_name", "Arcane Forge")
	ws.set_meta("tier", "Tier II")
	ws.set_meta("owner", "Arthur")
	ws.set_meta("is_locked", true)
	ws.set_meta("storage_count", 17)
	ws.set_meta("durability", 88.0)
	ws.set_meta("max_durability", 100.0)
	var winfo: Dictionary = inspector.inspect_node(ws)
	assert_eq(String(winfo.get("kind", "")), "workstation", "classifies workstation")
	assert_true(bool(winfo.get("is_locked", false)), "reports PIN lock status")
	assert_eq(int(winfo.get("storage_count", 0)), 17, "reports storage item count")
	assert_true(String(overlay.get_displayed_summary().get("subtitle", "")).contains("PIN Locked"), "overlay shows PIN Locked")

	# Ore Vein
	var ore := track_node(Node3D.new())
	ore.name = "Runic_Ore_Vein"
	ore.set_meta("ore_type", "Runic Iron")
	ore.set_meta("tier", "Rare")
	ore.set_meta("yield_min", 3)
	ore.set_meta("yield_max", 6)
	ore.set_meta("profession", "Mining")
	ore.set_meta("xp_hint", 35)
	var oinfo: Dictionary = inspector.inspect_node(ore)
	assert_eq(String(oinfo.get("kind", "")), "ore_vein", "classifies ore vein")
	assert_eq(int(oinfo.get("xp_hint", 0)), 35, "reports XP hint")
	assert_true(String(overlay.get_displayed_summary().get("stats_text", "")).contains("+35 XP"), "overlay shows XP hint")


func test_shiny_color_regions_and_creature_finder() -> void:
	inspector.set_active(true)
	var shiny_info: Dictionary = inspector.inspect_dict({
		"kind": "creature",
		"name": "Glimmer Stag",
		"species_name": "Glimmer_Stag",
		"level": 48,
		"creature_class": "Spirit",
		"hp": 420.0,
		"max_hp": 420.0,
		"is_shiny": true,
		"shiny_variant": "Solar-Gilded",
		"color_regions": {
			"primary": Color(0.95, 0.78, 0.25),
			"secondary": Color(0.18, 0.22, 0.36),
			"accent": Color(0.45, 0.95, 0.92),
		},
	})
	assert_true(bool(shiny_info.get("is_shiny", false)), "preserves is_shiny flag")
	assert_eq(String(shiny_info.get("shiny_variant", "")), "Solar-Gilded", "preserves shiny variant name")
	var sum: Dictionary = overlay.get_displayed_summary()
	assert_true(String(sum.get("shiny_text", "")).contains("Solar-Gilded"), "overlay renders Shiny! variant badge")
	assert_eq(int(sum.get("color_swatch_count", 0)), 3, "overlay renders 3 color region swatches")

	var finder_script := load("res://scripts/ui/creature_finder_panel.gd") as GDScript
	var finder: PanelContainer = track_node(finder_script.new())
	var c1 := track_node(MockCreatureNode.new())
	c1.name = "Thorn_Raptor_1"
	var c2 := track_node(MockCreatureNode.new())
	c2.name = "Alpha_Taros_Rex_2"
	c2.species_name = "Alpha_Taros_Rex"
	var found: Array[Dictionary] = finder.scan_creatures([c1, c2], Vector3.ZERO, "raptor", 10, false)
	assert_eq(found.size(), 1, "finder returns matching wild creatures")
	assert_eq(String(found[0].get("species_name", "")), "Thorn_Raptor", "matches species filter")
	assert_eq(CreatureFinderPanel.compute_bearing_cardinal(Vector3.ZERO, Vector3(0.0, 0.0, -50.0)), "N", "computes exact cardinal bearing")
	finder.select_beacon(found[0])
	assert_eq(String(finder.active_beacon.get("species_name", "")), "Thorn_Raptor", "stores active waypoint beacon")

