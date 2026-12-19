class_name HUDMapPanel
extends RefCounted

## Builds and renders the JourneyMap modal, Waygate/Anchor fast-travel list,
## Astral Teleport flash, and 96x96 tactical radar minimap image.

const UITheme := preload("res://scripts/ui/taros_ui_theme.gd")
const StationPanels := preload("res://scripts/ui/hud_station_panels.gd")


static func build(hud: HUDController) -> void:
	hud.teleport_flash = ColorRect.new()
	hud.teleport_flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	hud.teleport_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.teleport_flash.color = Color(0.28, 0.88, 1.0, 0.0)
	hud.add_child(hud.teleport_flash)

	hud.map_panel = PanelContainer.new()
	hud.map_panel.visible = false
	hud.map_panel.set_anchors_preset(Control.PRESET_CENTER)
	hud.map_panel.offset_left = -310.0
	hud.map_panel.offset_right = 310.0
	hud.map_panel.offset_top = -270.0
	hud.map_panel.offset_bottom = 270.0

	var scroll := ScrollContainer.new()
	scroll.set_anchors_preset(Control.PRESET_FULL_RECT)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 6)

	StationPanels.make_modal_header(hud, v, "WORLD MAP & ASTRAL WAYGATES")
	_build_map_preview_section(hud, v)
	_build_waygate_section(hud, v)
	_build_crossplay_save_section(hud, v)

	scroll.add_child(v)
	hud.map_panel.add_child(scroll)
	hud.add_child(hud.map_panel)


static func _build_map_preview_section(hud: HUDController, v: VBoxContainer) -> void:
	hud.worldmap_image = Image.create(91, 91, false, Image.FORMAT_RGB8)
	hud.worldmap_image.fill(Color(0.08, 0.10, 0.14))
	hud.worldmap_texture = ImageTexture.create_from_image(hud.worldmap_image)
	hud.worldmap_tex_rect = TextureRect.new()
	hud.worldmap_tex_rect.texture = hud.worldmap_texture
	hud.worldmap_tex_rect.custom_minimum_size = Vector2(360.0, 232.0)
	hud.worldmap_tex_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	hud.worldmap_tex_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	hud.worldmap_tex_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	v.add_child(hud.worldmap_tex_rect)

	var legend_lbl := Label.new()
	legend_lbl.text = "Legend: Visited Terrain · Slate=Fog · Gold=Town · Cyan=Waygate · Green=Bed · Magenta=Anchor"
	legend_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD
	legend_lbl.add_theme_font_size_override("font_size", 11)
	legend_lbl.add_theme_color_override("font_color", UITheme.COLOR_TEXT_SECONDARY)
	v.add_child(legend_lbl)

	hud.map_info_label = Label.new()
	hud.map_info_label.autowrap_mode = TextServer.AUTOWRAP_WORD
	v.add_child(hud.map_info_label)


static func _build_waygate_section(hud: HUDController, v: VBoxContainer) -> void:
	v.add_child(HSeparator.new())
	var tp_title := Label.new()
	tp_title.text = "ASTRAL WAYGATES & PERSONAL ANCHORS:"
	tp_title.add_theme_color_override("font_color", UITheme.COLOR_BRASS_BRIGHT)
	v.add_child(tp_title)

	var drop_anchor_btn := Button.new()
	drop_anchor_btn.text = "Drop Personal Astral Anchor Here [U] (Max 2)"
	drop_anchor_btn.pressed.connect(func():
		if hud.teleport_system != null and hud.player != null and hud.world != null:
			var res: Dictionary = hud.teleport_system.place_personal_anchor(hud.player.global_position, hud.player.current_region, hud.world)
			hud.push_log(String(res.get("message", "")))
			if bool(res.get("ok", false)) and hud.story_system != null and hud.progression != null:
				hud.story_system.advance_side_quest("sq_anchor", 1, hud.progression)
			rebuild_waygate_buttons(hud)
	)
	v.add_child(drop_anchor_btn)

	hud.waygate_list_vbox = VBoxContainer.new()
	v.add_child(hud.waygate_list_vbox)


static func _build_crossplay_save_section(hud: HUDController, v: VBoxContainer) -> void:
	v.add_child(HSeparator.new())
	hud.room_code_label = Label.new()
	hud.room_code_label.text = "Session: OFFLINE_SOLO"
	v.add_child(hud.room_code_label)

	var host_btn := Button.new()
	host_btn.text = "Host Co-op Room (WebSocket Port 9050)"
	host_btn.pressed.connect(func():
		if hud.crossplay != null:
			var code: String = hud.crossplay.host_online_crossplay_session(9050, true)
			var hidden: bool = hud.settings_system != null and hud.settings_system.streamer_privacy_mode
			hud.room_code_label.text = "Hosting Room: %s" % ("[HIDDEN]" if hidden else code)
	)
	v.add_child(host_btn)

	hud.join_url_edit = LineEdit.new()
	hud.join_url_edit.placeholder_text = "Host / IP (e.g. 127.0.0.1)"
	hud.join_url_edit.text = "127.0.0.1"
	v.add_child(hud.join_url_edit)

	hud.join_room_code_edit = LineEdit.new()
	hud.join_room_code_edit.placeholder_text = "Room code (required)"
	v.add_child(hud.join_room_code_edit)

	var join_btn := Button.new()
	join_btn.text = "Join Online Co-op Session"
	join_btn.pressed.connect(func():
		if hud.crossplay != null:
			var ok: bool = hud.crossplay.join_online_crossplay_session(
				hud.join_url_edit.text.strip_edges(),
				hud.join_room_code_edit.text.strip_edges(),
				hud.progression.character_name if hud.progression != null else "Traveler",
				9050,
				true
			)
			hud.push_log("Joining %s: %s" % [hud.join_url_edit.text, "OK" if ok else "Failed"])
	)
	v.add_child(join_btn)

	var save_btn := Button.new()
	save_btn.text = "Save Game (Manual Slot)"
	save_btn.pressed.connect(func():
		if hud.save_manager != null:
			hud.save_manager.save_game("manual")
		else:
			hud.push_log("Save system unavailable.")
	)
	v.add_child(save_btn)

	var load_btn := Button.new()
	load_btn.text = "Load Latest Save"
	load_btn.pressed.connect(func():
		if hud.save_manager != null:
			if hud.save_manager.load_game(""):
				hud._refresh_modal_labels()
		else:
			hud.push_log("Save system unavailable.")
	)
	v.add_child(load_btn)


static func rebuild_waygate_buttons(hud: HUDController) -> void:
	if hud.waygate_list_vbox == null or hud.teleport_system == null:
		return
	var hc: bool = hud.settings_system != null and hud.settings_system.high_contrast_hud
	for c in hud.waygate_list_vbox.get_children():
		c.queue_free()
	for g in hud.teleport_system.waygates:
		var gd: Dictionary = g as Dictionary
		var btn := Button.new()
		var unlocked: bool = bool(gd["unlocked"])
		btn.text = ("Warp -> %s" % gd["name"]) if unlocked else ("[Undiscovered] %s" % gd["name"])
		btn.disabled = not unlocked
		UITheme.style_button(btn, "secondary" if unlocked else "ghost", hc)
		var gid: String = String(gd["id"])
		btn.pressed.connect(func():
			var res: Dictionary = hud.teleport_system.fast_travel_to_waygate(gid, hud.player, hud.world)
			hud.push_log(String(res.get("message", "")))
			if bool(res.get("ok", false)):
				hud._close_all_panels()
		)
		hud.waygate_list_vbox.add_child(btn)
	for i: int in range(hud.teleport_system.personal_anchors.size()):
		var a: Dictionary = hud.teleport_system.personal_anchors[i] as Dictionary
		var abtn := Button.new()
		abtn.text = "Warp -> %s (Personal Anchor)" % a["name"]
		UITheme.style_button(abtn, "arcane", hc)
		var idx: int = i
		abtn.pressed.connect(func():
			var res: Dictionary = hud.teleport_system.fast_travel_to_personal_anchor(idx, hud.player, hud.world)
			hud.push_log(String(res.get("message", "")))
			if bool(res.get("ok", false)):
				hud._close_all_panels()
		)
		hud.waygate_list_vbox.add_child(abtn)
	hud._enforce_min_hit_targets(hud.waygate_list_vbox)


static func _plot_map_marker(img: Image, px: int, py: int, sz: int, col: Color) -> void:
	var w: int = img.get_width()
	var h: int = img.get_height()
	for dx: int in range(-sz, sz + 1):
		for dy: int in range(-sz, sz + 1):
			var ix: int = px + dx
			var iy: int = py + dy
			if ix >= 0 and ix < w and iy >= 0 and iy < h:
				img.set_pixel(ix, iy, col)


static func render_journeymap_image(hud: HUDController, img: Image, center_chunk: Vector2i, half_span: int, fwd3: Vector3) -> void:
	if img == null or hud.world == null:
		return
	img.fill(Color(0.08, 0.10, 0.14))
	var store: ChunkRegionStore = hud.world.region_store
	var w: int = img.get_width()
	var h: int = img.get_height()
	if store != null:
		for k in store.explored_chunks.keys():
			var cc: Vector2i = k as Vector2i
			var px: int = (cc.x - center_chunk.x) + half_span
			var py: int = (cc.y - center_chunk.y) + half_span
			if px >= 0 and px < w and py >= 0 and py < h:
				img.set_pixel(px, py, store.get_explored_color(cc))
	for t in hud.world.towns:
		var td: Dictionary = t as Dictionary
		var tc: Vector2i = hud.world.world_to_chunk(td["pos"] as Vector3)
		_plot_map_marker(img, (tc.x - center_chunk.x) + half_span, (tc.y - center_chunk.y) + half_span, 0, Color(1.0, 0.84, 0.24))
	if store != null:
		for bed in store.get_all_placed_of_type("bed"):
			var bd: Dictionary = bed as Dictionary
			var pa: Array = bd.get("pos", []) as Array
			if pa.size() == 3:
				var bc: Vector2i = hud.world.world_to_chunk(Vector3(float(pa[0]), float(pa[1]), float(pa[2])))
				_plot_map_marker(img, (bc.x - center_chunk.x) + half_span, (bc.y - center_chunk.y) + half_span, 0, Color(0.32, 0.96, 0.45))
	if hud.teleport_system != null:
		for g in hud.teleport_system.waygates:
			var gd: Dictionary = g as Dictionary
			if bool(gd["unlocked"]):
				var gc: Vector2i = hud.world.world_to_chunk(gd["pos"] as Vector3)
				_plot_map_marker(img, (gc.x - center_chunk.x) + half_span, (gc.y - center_chunk.y) + half_span, 0, Color(0.28, 0.94, 1.0))
		for a in hud.teleport_system.personal_anchors:
			var ad: Dictionary = a as Dictionary
			var ac: Vector2i = hud.world.world_to_chunk(ad["pos"] as Vector3)
			_plot_map_marker(img, (ac.x - center_chunk.x) + half_span, (ac.y - center_chunk.y) + half_span, 0, Color(0.95, 0.35, 0.92))
	_plot_map_marker(img, half_span, half_span, 1, Color(1.0, 1.0, 1.0))
	_plot_map_marker(img, half_span + roundi(fwd3.x * 2.0), half_span + roundi(fwd3.z * 2.0), 0, Color(1.0, 0.25, 0.25))


static func render_tactical_minimap_image(hud: HUDController, img: Image, center_pos: Vector3, fwd3: Vector3) -> void:
	if img == null or hud.world == null:
		return
	var w: int = img.get_width()
	var h: int = img.get_height()
	var half_x: float = float(w - 1) * 0.5
	var half_y: float = float(h - 1) * 0.5
	var m_per_px: float = 2.0
	var heights: PackedFloat32Array = _sample_minimap_heights(hud.world, center_pos, w, h, half_x, half_y, m_per_px)
	_paint_minimap_terrain(hud.world, img, heights, center_pos, w, h, half_x, half_y, m_per_px)
	_paint_minimap_markers(hud, img, center_pos, fwd3, w, h, half_x, half_y, 1.0 / m_per_px)


static func _sample_minimap_heights(wld: WorldManager, center_pos: Vector3, w: int, h: int, half_x: float, half_y: float, m_per_px: float) -> PackedFloat32Array:
	var gw: int = w + 1
	var gh: int = h + 1
	var heights := PackedFloat32Array()
	heights.resize(gw * gh)
	for gy: int in range(gh):
		var wz_g: float = center_pos.z + (float(gy) - half_y) * m_per_px
		var row_off: int = gy * gw
		for gx: int in range(gw):
			var wx_g: float = center_pos.x + (float(gx) - half_x) * m_per_px
			heights[row_off + gx] = wld.get_terrain_height(wx_g, wz_g)
	return heights


static func _paint_minimap_terrain(wld: WorldManager, img: Image, heights: PackedFloat32Array, center_pos: Vector3, w: int, h: int, half_x: float, half_y: float, m_per_px: float) -> void:
	var gw: int = w + 1
	for py: int in range(h):
		var wz: float = center_pos.z + (float(py) - half_y) * m_per_px
		var row0: int = py * gw
		var row1: int = (py + 1) * gw
		for px: int in range(w):
			var wx: float = center_pos.x + (float(px) - half_x) * m_per_px
			var th: float = heights[row0 + px]
			var col: Color
			if th < -1.8:
				var depth_t: float = clampf((-1.8 - th) / 14.0, 0.0, 1.0)
				col = Color(0.14, 0.42, 0.58).lerp(Color(0.06, 0.18, 0.34), depth_t)
			elif wld.get_river_factor(wx, wz) > 0.48:
				col = Color(0.16, 0.48, 0.70)
			else:
				col = wld._biome_base_color(wld.get_biome_at(wx, wz))
				var dh_x: float = th - heights[row0 + px + 1]
				var dh_z: float = th - heights[row1 + px]
				var shade: float = clampf((dh_x * 0.65 + dh_z * 0.55) * 0.12 + clampf(th / 64.0, -0.10, 0.16), -0.24, 0.24)
				col = col.lightened(shade) if shade >= 0.0 else col.darkened(-shade)
				if absf(fposmod(th, 8.0)) < 0.42:
					col = col.darkened(0.10)
			img.set_pixel(px, py, col)


static func _paint_minimap_markers(hud: HUDController, img: Image, center_pos: Vector3, fwd3: Vector3, w: int, h: int, half_x: float, half_y: float, px_per_m: float) -> void:
	_plot_world_markers(img, hud.world.pathway_shrines, center_pos, half_x, half_y, px_per_m, w, h, 1, Color(0.76, 0.48, 1.0))
	_plot_world_markers(img, hud.world.towns, center_pos, half_x, half_y, px_per_m, w, h, 1, Color(1.0, 0.84, 0.24))
	if hud.teleport_system != null:
		for g_var in hud.teleport_system.waygates:
			var g: Dictionary = g_var as Dictionary
			if bool(g.get("unlocked", false)):
				_plot_single_world_pt(img, g.get("pos", Vector3.ZERO) as Vector3, center_pos, half_x, half_y, px_per_m, w, h, 1, Color(0.28, 0.94, 1.0))
		_plot_world_markers(img, hud.teleport_system.personal_anchors, center_pos, half_x, half_y, px_per_m, w, h, 1, Color(0.95, 0.35, 0.92))
	_plot_world_markers(img, hud.world.npcs, center_pos, half_x, half_y, px_per_m, w, h, 0, Color(0.32, 0.94, 0.58))
	if hud.is_inside_tree() and hud.get_tree() != null:
		for e_node in hud.get_tree().get_nodes_in_group("enemies"):
			if e_node is Node3D and is_instance_valid(e_node):
				_plot_single_world_pt(img, (e_node as Node3D).global_position, center_pos, half_x, half_y, px_per_m, w, h, 0, Color(0.96, 0.26, 0.32))
	var cx: int = roundi(half_x)
	var cy: int = roundi(half_y)
	_plot_map_marker(img, cx, cy, 1, Color(1.0, 1.0, 1.0))
	var f2: Vector2 = Vector2(fwd3.x, fwd3.z)
	f2 = f2.normalized() if f2.length_squared() > 0.0001 else Vector2(0.0, -1.0)
	_plot_map_marker(img, cx + roundi(f2.x * 3.0), cy + roundi(f2.y * 3.0), 0, Color(1.0, 0.85, 0.28))


static func _plot_world_markers(img: Image, list: Array, center_pos: Vector3, half_x: float, half_y: float, px_per_m: float, w: int, h: int, sz: int, col: Color) -> void:
	for item_var in list:
		var item: Dictionary = item_var as Dictionary
		_plot_single_world_pt(img, item.get("pos", Vector3.ZERO) as Vector3, center_pos, half_x, half_y, px_per_m, w, h, sz, col)


static func _plot_single_world_pt(img: Image, wp: Vector3, center_pos: Vector3, half_x: float, half_y: float, px_per_m: float, w: int, h: int, sz: int, col: Color) -> void:
	var px: int = roundi(half_x + (wp.x - center_pos.x) * px_per_m)
	var py: int = roundi(half_y + (wp.z - center_pos.z) * px_per_m)
	if px >= 0 and px < w and py >= 0 and py < h:
		_plot_map_marker(img, px, py, sz, col)


static func refresh_minimap_texture(hud: HUDController) -> void:
	if hud.world == null or hud.player == null or hud.minimap_image == null or hud.minimap_texture == null:
		return
	var pc: Vector2i = hud.world.world_to_chunk(hud.player.global_position)
	var fwd3: Vector3 = -hud.player.transform.basis.z
	render_tactical_minimap_image(hud, hud.minimap_image, hud.player.global_position, fwd3)
	hud.minimap_texture.update(hud.minimap_image)
	if hud._minimap_chevron != null:
		var f2: Vector2 = Vector2(fwd3.x, fwd3.z)
		hud._minimap_chevron.set("heading_dir", f2.normalized() if f2.length_squared() > 0.0001 else Vector2(0.0, -1.0))
		hud._minimap_chevron.queue_redraw()
	if hud.minimap_footer_label != null:
		hud.minimap_footer_label.text = "[%d, %d] · ±96m" % [pc.x, pc.y]


static func refresh_worldmap_texture(hud: HUDController) -> void:
	if hud.world == null or hud.player == null or hud.worldmap_image == null or hud.worldmap_texture == null:
		return
	var pc: Vector2i = hud.world.world_to_chunk(hud.player.global_position)
	var fwd3: Vector3 = -hud.player.transform.basis.z
	render_journeymap_image(hud, hud.worldmap_image, pc, 45, fwd3)
	hud.worldmap_texture.update(hud.worldmap_image)


static func refresh_map_info_text(hud: HUDController) -> void:
	if hud.map_info_label != null and hud.player != null and hud.world != null:
		var pc: Vector2i = hud.world.world_to_chunk(hud.player.global_position)
		var explored_cnt: int = hud.world.region_store.explored_chunks.size() if hud.world.region_store != null else 0
		hud.map_info_label.text = "Region: %s | Pos: (%.0f, %.0f, %.0f) | Chunk: (%d, %d) | Seed: %d\nChunks: %d/%d | Explored: %d | Build Mode [B]: %s" % [
			hud.player.current_region, hud.player.global_position.x, hud.player.global_position.y, hud.player.global_position.z,
			pc.x, pc.y, hud.world.world_seed,
			hud.optimizer.active_chunk_ring.size() if hud.optimizer != null else 0,
			hud.optimizer.get_max_active_chunks() if hud.optimizer != null else 49,
			explored_cnt,
			PlayerController.BUILD_TOOLS[hud.player.build_tool_index].to_upper() if hud.player.build_mode_active else "OFF"
		]
	refresh_worldmap_texture(hud)
