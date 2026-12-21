extends TarosTestSuite

const MinimapW := preload("res://scripts/ui/minimap_widget.gd")
const MapPanel := preload("res://scripts/ui/hud_map_panel.gd")


func suite_name() -> String:
	return "journeymap_minimap"


func test_waypoint_crud_and_cap() -> void:
	MinimapW.reset_shared_state()
	var wp1: Dictionary = MinimapW.add_waypoint("Harbor Pier", Vector3(120.0, 2.0, 10.0), MinimapW.resolve_color_preset("Cyan"))
	assert_eq(MinimapW.get_waypoints().size(), 1, "one waypoint stored")
	assert_eq(String(wp1.get("name", "")), "Harbor Pier", "waypoint name preserved")
	assert_eq(wp1.get("pos", Vector3.ZERO) as Vector3, Vector3(120.0, 2.0, 10.0), "waypoint pos preserved")

	var wp_blank: Dictionary = MinimapW.add_waypoint("   ", Vector3(5.0, 0.0, -5.0), MinimapW.resolve_color_preset("Gold"))
	assert_true(String(wp_blank.get("name", "")).begins_with("Waypoint "), "blank name sanitized")

	var removed: bool = MinimapW.remove_waypoint(String(wp1.get("id", "")))
	assert_true(removed, "remove_waypoint returns true for existing id")
	assert_false(MinimapW.remove_waypoint("wp_missing"), "remove_waypoint returns false for missing id")
	assert_eq(MinimapW.get_waypoints().size(), 1, "remaining waypoint count is 1")

	for i: int in range(MinimapW.MAX_WAYPOINTS + 5):
		MinimapW.add_waypoint("CapTest %d" % i, Vector3(float(i), 0.0, 0.0))
	assert_eq(MinimapW.get_waypoints().size(), MinimapW.MAX_WAYPOINTS, "waypoints capped at MAX_WAYPOINTS")
	MinimapW.reset_shared_state()


func test_last_death_beacon_and_save_roundtrip() -> void:
	MinimapW.reset_shared_state()
	var death_pos := Vector3(48.0, 3.0, -64.0)
	var d: Dictionary = MinimapW.set_last_death_waypoint(death_pos, "Ashwood")
	assert_eq(String(d.get("kind", "")), "death", "last death has kind=death")
	assert_eq(MinimapW.get_last_death_waypoint().get("pos", Vector3.ZERO) as Vector3, death_pos, "last death pos matches")

	var wp: Dictionary = MinimapW.add_waypoint("Odyssey Dock", Vector3(-165.0, 0.0, 155.0), MinimapW.resolve_color_preset("Ivory"))
	var bcn: Dictionary = MinimapW.set_finder_beacon(Vector3(30.0, 0.0, -40.0), "Shiny Rex", true, String(wp.get("id", "")))
	assert_true(bool(bcn.get("is_shiny", false)), "beacon marks Shiny target")
	assert_false(MinimapW.get_active_beacon().is_empty(), "active beacon populated")

	var saved: Dictionary = MinimapW.to_save_dict()
	MinimapW.reset_shared_state()
	assert_eq(MinimapW.get_waypoints().size(), 0, "state cleared before load")
	assert_true(MinimapW.get_last_death_waypoint().is_empty(), "last death cleared before load")

	MinimapW.from_save_dict(saved)
	assert_eq(MinimapW.get_waypoints().size(), 1, "waypoint restored from save")
	assert_eq(String(MinimapW.get_waypoints()[0].get("name", "")), "Odyssey Dock", "restored waypoint name matches")
	assert_eq(MinimapW.get_last_death_waypoint().get("pos", Vector3.ZERO) as Vector3, death_pos, "restored last death pos matches")
	MinimapW.reset_shared_state()


func test_rotation_projection_and_bearing() -> void:
	# Point directly east (+X) from origin; when facing North (heading=0), east projects to +X (right).
	var east_pt := Vector3(50.0, 0.0, 0.0)
	var north_proj: Dictionary = MinimapW.project_world_to_minimap(east_pt, Vector3.ZERO, 0.0, 60.0, 100.0, true)
	var off_n: Vector2 = north_proj["offset"] as Vector2
	assert_true(absf(off_n.x - 30.0) < 0.01 and absf(off_n.y) < 0.01, "east projects right when facing north")
	assert_false(bool(north_proj["clamped"]), "in-range point is not clamped")

	# Point beyond map radius gets clamped to the minimap ring edge.
	var far_proj: Dictionary = MinimapW.project_world_to_minimap(Vector3(500.0, 0.0, 0.0), Vector3.ZERO, 0.0, 60.0, 100.0, true)
	assert_true(bool(far_proj["clamped"]), "far point is clamped to edge")
	assert_true(absf((far_proj["offset"] as Vector2).length() - 60.0) < 0.1, "clamped vector sits on ring radius")

	var bd: Dictionary = MinimapW.compute_bearing_and_distance(Vector3.ZERO, Vector3(0.0, 0.0, -100.0))
	assert_eq(String(bd.get("cardinal", "")), "N", "negative Z maps to North")
	assert_true(absf(float(bd.get("distance", 0.0)) - 100.0) < 0.01, "distance is 100m")


func test_journeymap_and_minimap_plot_markers() -> void:
	MinimapW.reset_shared_state()
	var wld := WorldManager.new()
	var hud := HUDController.new()
	hud.world = wld

	var death_pos := Vector3(160.0, 0.0, 160.0)
	MinimapW.set_last_death_waypoint(death_pos, "Plaza")
	var wp_pos := Vector3(-160.0, 0.0, -160.0)
	MinimapW.add_waypoint("Camp", wp_pos, Color(0.28, 0.92, 1.0))

	var jmap := Image.create(91, 91, false, Image.FORMAT_RGB8)
	MapPanel.render_journeymap_image(hud, jmap, Vector2i(0, 0), 45, Vector3(0.0, 0.0, -1.0))
	var dc: Vector2i = wld.world_to_chunk(death_pos)
	var d_px: Color = jmap.get_pixel(45 + dc.x, 45 + dc.y)
	assert_true(d_px.r > 0.8 and d_px.g < 0.4, "last death crimson X plotted on journeymap")

	var wc: Vector2i = wld.world_to_chunk(wp_pos)
	var w_px: Color = jmap.get_pixel(45 + wc.x, 45 + wc.y)
	assert_true(w_px.b > 0.8 and w_px.g > 0.8, "custom cyan waypoint plotted on journeymap")

	var od_pos: Vector3 = MinimapW.resolve_odyssey_ruins_pos(wld)
	var oc: Vector2i = wld.world_to_chunk(od_pos)
	var o_px: Color = jmap.get_pixel(45 + oc.x, 45 + oc.y)
	assert_true(o_px.r > 0.85 and o_px.g > 0.85 and o_px.b > 0.78, "Odyssey Ruins ivory marker plotted on journeymap")

	var widget := MinimapW.new()
	assert_true(is_equal_approx(widget.cycle_zoom(), 1.0), "cycle_zoom switches 2.0 -> 1.0")
	assert_false(widget.toggle_rotation_mode(), "toggle_rotation_mode toggles true -> false")
	widget.free()
	hud.free()
	wld.free()
	MinimapW.reset_shared_state()


func test_distinct_standard_variant_and_cave_colors() -> void:
	# 4 Shiny variants must be distinct
	var shiny_seen: Dictionary = {}
	for sv in ["Solar-Gilded", "Abyssal-Prism", "Astral-Flame", "Frost-Crystal"]:
		var col: Color = MinimapW.resolve_shiny_color(sv)
		var hex: String = col.to_html(false)
		assert_false(shiny_seen.has(hex), "Shiny variant %s has distinct color %s" % [sv, hex])
		shiny_seen[hex] = true

	# 4 creature roles must be distinct
	var role_seen: Dictionary = {}
	for role in ["passive", "hostile", "boss", "tamed"]:
		var col: Color = MinimapW.resolve_creature_color(role)
		var hex: String = col.to_html(false)
		assert_false(role_seen.has(hex), "Creature role %s has distinct color %s" % [role, hex])
		role_seen[hex] = true

	# 6 primary job workstations must be distinct
	var ws_seen: Dictionary = {}
	for sid in ["iron_forge", "masonry_wheel", "alchemy_alembic", "shipwright_bench", "weaver_loom", "runic_table"]:
		var col: Color = MinimapW.resolve_workstation_color(sid)
		var hex: String = col.to_html(false)
		assert_false(ws_seen.has(hex), "Workstation %s has distinct color %s" % [sid, hex])
		ws_seen[hex] = true
	assert_eq(MinimapW.resolve_workstation_color("upgrade_station"), MinimapW.resolve_workstation_color("creature_hatchery"), "S+/CS stations share yellow")

	# 5 ores and 3 fruit categories must be distinct
	var ore_seen: Dictionary = {}
	for ore in ["iron", "spirit_crystal", "astral_geode", "obsidian", "sun_gold"]:
		var hex: String = MinimapW.resolve_ore_color(ore).to_html(false)
		assert_false(ore_seen.has(hex), "Ore %s has distinct color %s" % [ore, hex])
		ore_seen[hex] = true

	var fruit_seen: Dictionary = {}
	for fcat in ["elemental", "beast_form", "arcane"]:
		var hex: String = MinimapW.resolve_fruit_color(fcat).to_html(false)
		assert_false(fruit_seen.has(hex), "Fruit category %s has distinct color %s" % [fcat, hex])
		fruit_seen[hex] = true

	# Natural caves use standard Brown (r > g > b)
	var cc: Color = MinimapW.COLOR_CAVE
	assert_true(cc.r > cc.g and cc.g > cc.b, "natural cave marker color is brown")

