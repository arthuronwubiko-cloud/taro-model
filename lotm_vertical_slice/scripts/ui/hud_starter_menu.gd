class_name HUDStarterMenu
extends RefCounted

## Builds and manages the Minecraft: Java Edition Title Screen, Select World / Create New World flow,
## Male/Female 3-Tab Character Creator, and Direct Co-op Multiplayer Hub.
## Preserves sunlit 09:30 panorama, zero HUD/nameplates on menus, and unclipped Creator dropdowns.

const UITheme := preload("res://scripts/ui/taros_ui_theme.gd")
const WorldCreationPanelScript := preload("res://scripts/ui/world_creation_panel.gd")
const LoadingScreenOverlayScript := preload("res://scripts/ui/loading_screen_overlay.gd")

const _TITLE_SPLASHES: Array[String] = [
	"Sail the Archipelago!",
	"34 Beasts & 9 Mystic Fruits!",
	"Forge Your Own Shelter!",
	"Master 22 Pathways!",
	"Dawnlight Hub Awaits!",
	"Co-op Ready · Cross-Play!"
]


class _FlankVectorIcon:
	extends Control

	var kind: String = "voice"

	func _init(p_kind: String = "voice") -> void:
		kind = p_kind
		set_anchors_preset(Control.PRESET_FULL_RECT)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var c: Vector2 = size * 0.5
		var col := Color("#FFF6D6")
		var sh := Color(0.03, 0.04, 0.07, 0.90)
		if kind == "voice":
			# Crisp vector speaker horn + soundwave arcs
			var horn := PackedVector2Array([
				c + Vector2(-9.0, -3.5),
				c + Vector2(-4.5, -3.5),
				c + Vector2(0.5, -8.0),
				c + Vector2(0.5, 8.0),
				c + Vector2(-4.5, 3.5),
				c + Vector2(-9.0, 3.5),
			])
			draw_colored_polygon(horn, col)
			draw_arc(c + Vector2(1.5, 0.0), 4.8, -0.75, 0.75, 12, sh, 2.8)
			draw_arc(c + Vector2(1.5, 0.0), 4.8, -0.75, 0.75, 12, UITheme.COLOR_JAVA_SPLASH, 1.8)
			draw_arc(c + Vector2(1.5, 0.0), 8.2, -0.85, 0.85, 14, col, 1.6)
		else:
			# Crisp vector Accessibility emblem (star-person silhouette inside luminous ring)
			draw_arc(c, 11.0, 0.0, TAU, 24, sh, 2.6)
			draw_arc(c, 11.0, 0.0, TAU, 24, col, 1.6)
			draw_circle(c + Vector2(0.0, -5.5), 2.3, UITheme.COLOR_JAVA_SPLASH)
			draw_line(c + Vector2(-6.5, -1.8), c + Vector2(6.5, -1.8), col, 2.0)
			draw_line(c + Vector2(0.0, -1.8), c + Vector2(0.0, 3.2), col, 2.2)
			draw_line(c + Vector2(0.0, 3.0), c + Vector2(-3.8, 8.0), col, 2.0)
			draw_line(c + Vector2(0.0, 3.0), c + Vector2(3.8, 8.0), col, 2.0)


class _TitleLogoScrim:
	extends Control

	func _init() -> void:
		name = "TitleLogoScrim"
		set_anchors_preset(Control.PRESET_FULL_RECT)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var sz: Vector2 = size if size.x > 40.0 else Vector2(640.0, 128.0)
		var c := Vector2(sz.x * 0.5, sz.y * 0.44)
		# Soft feathered radial/pill obsidian scrim behind the wordmark for AAA daylight contrast
		var layers: Array[Array] = [
			[0.98, 0.92, Color(0.03, 0.04, 0.07, 0.14)],
			[0.88, 0.78, Color(0.03, 0.04, 0.07, 0.24)],
			[0.76, 0.64, Color(0.04, 0.05, 0.08, 0.36)],
			[0.62, 0.50, Color(0.05, 0.06, 0.10, 0.46)],
		]
		for layer: Array in layers:
			var rx: float = sz.x * 0.5 * float(layer[0])
			var ry: float = sz.y * 0.5 * float(layer[1])
			var pts := PackedVector2Array()
			var segs: int = 36
			for i in range(segs):
				var ang: float = float(i) * TAU / float(segs)
				pts.append(c + Vector2(cos(ang) * rx, sin(ang) * ry))
			draw_colored_polygon(pts, layer[2] as Color)
		# Subtle warm golden horizon hairline beneath wordmark
		var half_line: float = minf(sz.x * 0.38, 230.0)
		draw_line(
			Vector2(c.x - half_line, c.y + 18.0),
			Vector2(c.x + half_line, c.y + 18.0),
			Color(0.95, 0.78, 0.38, 0.45),
			1.5,
			true
		)


class _TitleJavaOverlay:
	extends Control

	var hud_ref: HUDController = null
	var owner_panel: Control = null
	var splash_label: Label = null
	var pulse_time: float = 0.0

	func _init() -> void:
		name = "TitleJavaOverlay"
		top_level = true
		set_anchors_preset(Control.PRESET_FULL_RECT)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _process(delta: float) -> void:
		if owner_panel != null:
			var want_vis: bool = owner_panel.visible and hud_ref != null and not hud_ref.game_started and hud_ref._start_active_view == "title"
			if visible != want_vis:
				visible = want_vis
		if not visible:
			return
		step_splash_pulse(delta)

	func step_splash_pulse(delta: float) -> void:
		if splash_label == null:
			return
		splash_label.pivot_offset = splash_label.size * 0.5
		var reduced: bool = hud_ref != null and hud_ref.settings_system != null and hud_ref.settings_system.reduced_motion
		if reduced:
			splash_label.scale = Vector2.ONE
			return
		pulse_time += delta
		# Smooth ~2 Hz scale pulse matching Minecraft: Java Edition splash cadence
		var wave: float = 0.5 + 0.5 * sin(pulse_time * TAU * 2.0)
		var s: float = lerpf(1.0, 1.075, wave)
		splash_label.scale = Vector2(s, s)


static func build(hud: HUDController) -> void:
	hud.start_panel = PanelContainer.new()
	hud.start_panel.name = "StartPanel"
	hud.start_panel.set_anchors_preset(Control.PRESET_LEFT_WIDE)
	hud.start_panel.offset_left = 18.0
	hud.start_panel.offset_right = 458.0
	hud.start_panel.offset_top = 20.0
	hud.start_panel.offset_bottom = -20.0

	var root_margin := VBoxContainer.new()
	root_margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	root_margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root_margin.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root_margin.add_theme_constant_override("separation", 8)

	_build_title_view(hud, root_margin)
	_build_creator_view(hud, root_margin)
	_build_multiplayer_view(hud, root_margin)

	hud.start_panel.add_child(root_margin)
	hud.add_child(hud.start_panel)

	hud.world_creation_panel = WorldCreationPanelScript.new()
	hud.world_creation_panel.bind_voice_context(hud.settings_system, hud.dialogue_system)
	hud.world_creation_panel.back_requested.connect(func(): show_view(hud, "title"))
	hud.world_creation_panel.open_creator_requested.connect(func():
		show_view(hud, "creator")
		apply_live_preview(hud)
	)
	hud.world_creation_panel.play_existing_requested.connect(func(slot_name: String):
		_launch_saved_world_with_loading(hud, slot_name)
	)
	hud.world_creation_panel.create_world_requested.connect(func(config: Dictionary):
		start_new_world_flow(hud, config)
	)
	hud.world_creation_panel.set_cycle_variant_callback(func():
		cycle_character_variant(hud)
	)
	hud.world_creation_panel.job_changed.connect(func(job_id: String):
		_sync_creator_job_from_id(hud, job_id)
	)
	hud.add_child(hud.world_creation_panel)

	hud.loading_screen_overlay = LoadingScreenOverlayScript.new()
	hud.add_child(hud.loading_screen_overlay)

	refresh_culture(hud)
	refresh_race_lineage(hud)
	populate_character_variants(hud)
	select_creator_tab(hud, "identity")
	sync_body_type_pills(hud)
	apply_live_preview(hud)
	show_view(hud, "title")
	refresh_title_state(hud)


static func _build_title_view(hud: HUDController, root_margin: VBoxContainer) -> void:
	var v := VBoxContainer.new()
	v.name = "TitleView"
	hud._start_view_title = v
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var overlay := _TitleJavaOverlay.new()
	overlay.hud_ref = hud
	overlay.owner_panel = hud.start_panel
	v.add_child(overlay)

	# 1. Wordmark + Edition Subtitle + Tilted Pulsing Splash Text (~12%–28% from top)
	var header_anchor := Control.new()
	header_anchor.name = "TitleWordmarkBlock"
	header_anchor.anchor_left = 0.5
	header_anchor.anchor_right = 0.5
	header_anchor.anchor_top = 0.12
	header_anchor.anchor_bottom = 0.30
	header_anchor.offset_left = -336.0
	header_anchor.offset_right = 336.0
	header_anchor.offset_top = 0.0
	header_anchor.offset_bottom = 0.0
	header_anchor.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.add_child(header_anchor)

	var logo_scrim := _TitleLogoScrim.new()
	header_anchor.add_child(logo_scrim)

	var header_v := VBoxContainer.new()
	header_v.set_anchors_preset(Control.PRESET_FULL_RECT)
	header_v.alignment = BoxContainer.ALIGNMENT_CENTER
	header_v.add_theme_constant_override("separation", 6)
	header_v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	header_anchor.add_child(header_v)

	var title_stack := Control.new()
	title_stack.custom_minimum_size = Vector2(640.0, 52.0)
	title_stack.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var title_emboss := Label.new()
	title_emboss.name = "TitleWordmarkEmboss"
	title_emboss.text = "LEGENDS OF THE TAROS"
	title_emboss.set_anchors_preset(Control.PRESET_FULL_RECT)
	title_emboss.offset_top = 3.0
	title_emboss.offset_bottom = 3.0
	title_emboss.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title_emboss.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	UITheme.apply_display_font(title_emboss, 39, Color(0.84, 0.58, 0.16, 0.92))
	title_emboss.add_theme_color_override("font_outline_color", Color(0.02, 0.02, 0.04, 0.98))
	title_emboss.add_theme_constant_override("outline_size", 9)
	title_emboss.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title_stack.add_child(title_emboss)

	var title_h := Label.new()
	title_h.name = "TitleWordmarkLabel"
	title_h.text = "LEGENDS OF THE TAROS"
	title_h.set_anchors_preset(Control.PRESET_FULL_RECT)
	title_h.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title_h.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	UITheme.apply_display_font(title_h, 39, Color("#FFF4D6"))
	title_h.add_theme_color_override("font_outline_color", Color(0.04, 0.03, 0.02, 0.96))
	title_h.add_theme_constant_override("outline_size", 6)
	title_h.add_theme_color_override("font_shadow_color", Color(0.76, 0.52, 0.14, 0.85))
	title_h.add_theme_constant_override("shadow_offset_x", 0)
	title_h.add_theme_constant_override("shadow_offset_y", 2)
	title_h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title_stack.add_child(title_h)
	header_v.add_child(title_stack)

	var sub_center := CenterContainer.new()
	sub_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sub_pill := PanelContainer.new()
	sub_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sub_sb := StyleBoxFlat.new()
	sub_sb.bg_color = Color(0.05, 0.06, 0.10, 0.58)
	sub_sb.border_color = Color(0.90, 0.74, 0.39, 0.85)
	sub_sb.set_border_width_all(1)
	sub_sb.set_corner_radius_all(3)
	sub_sb.content_margin_left = 18.0
	sub_sb.content_margin_right = 18.0
	sub_sb.content_margin_top = 3.0
	sub_sb.content_margin_bottom = 3.0
	sub_pill.add_theme_stylebox_override("panel", sub_sb)

	var title_sub := Label.new()
	title_sub.name = "TitleEditionSubtitleLabel"
	title_sub.text = "THE DAY HAS COME"
	title_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UITheme.apply_display_font(title_sub, 14, Color("#FFF3D1"))
	title_sub.add_theme_color_override("font_outline_color", Color(0.03, 0.04, 0.07, 0.95))
	title_sub.add_theme_constant_override("outline_size", 3)
	sub_pill.add_child(title_sub)
	sub_center.add_child(sub_pill)
	header_v.add_child(sub_center)

	# Tilted Pulsing Splash Text anchored at bottom-right corner of the wordmark/subtitle block
	var splash_lbl := Label.new()
	splash_lbl.name = "TitleSplashLabel"
	splash_lbl.text = _TITLE_SPLASHES[Time.get_ticks_msec() % _TITLE_SPLASHES.size()]
	splash_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	splash_lbl.anchor_left = 1.0
	splash_lbl.anchor_right = 1.0
	splash_lbl.anchor_top = 1.0
	splash_lbl.anchor_bottom = 1.0
	splash_lbl.offset_left = -250.0
	splash_lbl.offset_right = 20.0
	splash_lbl.offset_top = -34.0
	splash_lbl.offset_bottom = -4.0
	splash_lbl.rotation_degrees = -19.0
	UITheme.apply_bold_font(splash_lbl, 16, UITheme.COLOR_JAVA_SPLASH)
	splash_lbl.add_theme_color_override("font_outline_color", Color(0.06, 0.04, 0.01, 0.96))
	splash_lbl.add_theme_constant_override("outline_size", 3)
	splash_lbl.add_theme_color_override("font_shadow_color", Color(0.04, 0.03, 0.01, 0.90))
	splash_lbl.add_theme_constant_override("shadow_offset_x", 2)
	splash_lbl.add_theme_constant_override("shadow_offset_y", 2)
	splash_lbl.pivot_offset = Vector2(135.0, 15.0)
	splash_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	header_anchor.add_child(splash_lbl)
	overlay.splash_label = splash_lbl

	# 2. Centered Button Stack starting around ~46% screen height (Java Edition 1.20/1.21 exact geometry)
	_build_title_buttons(hud, overlay)

	# 3. Exact Java Edition Corner Footers (100% opaque white with 1px dark drop shadow, inset 10px)
	var ver_footer := Label.new()
	ver_footer.name = "TitleVersionFooterLabel"
	var app_ver: String = str(ProjectSettings.get_setting("application/config/version", "1.7.0"))
	ver_footer.text = "Legends of the Taros v%s (Godot 4.3)" % app_ver
	ver_footer.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	ver_footer.grow_vertical = Control.GROW_DIRECTION_BEGIN
	ver_footer.offset_left = 10.0
	ver_footer.offset_bottom = -10.0
	ver_footer.offset_top = -32.0
	ver_footer.offset_right = 340.0
	UITheme.apply_bold_font(ver_footer, 12, Color("#FFFFFF"))
	ver_footer.add_theme_color_override("font_shadow_color", Color(0.02, 0.03, 0.05, 0.95))
	ver_footer.add_theme_constant_override("shadow_offset_x", 1)
	ver_footer.add_theme_constant_override("shadow_offset_y", 1)
	ver_footer.add_theme_color_override("font_outline_color", Color(0.02, 0.03, 0.05, 0.88))
	ver_footer.add_theme_constant_override("outline_size", 2)
	ver_footer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.add_child(ver_footer)

	var copy_btn := Button.new()
	copy_btn.name = "TitleCopyrightFooterButton"
	copy_btn.text = "Open-License Community Build · Attribution & Copyright"
	copy_btn.flat = true
	copy_btn.set_meta("compact_toggle", true)
	copy_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	copy_btn.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	copy_btn.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	copy_btn.grow_vertical = Control.GROW_DIRECTION_BEGIN
	copy_btn.offset_right = -10.0
	copy_btn.offset_bottom = -10.0
	copy_btn.offset_top = -34.0
	copy_btn.offset_left = -460.0
	copy_btn.alignment = HORIZONTAL_ALIGNMENT_RIGHT
	var bf: Font = UITheme.get_bold_font()
	if bf != null:
		copy_btn.add_theme_font_override("font", bf)
	copy_btn.add_theme_font_size_override("font_size", 12)
	copy_btn.add_theme_color_override("font_color", Color("#FFFFFF"))
	copy_btn.add_theme_color_override("font_hover_color", UITheme.COLOR_JAVA_SPLASH)
	copy_btn.add_theme_color_override("font_focus_color", UITheme.COLOR_JAVA_SPLASH)
	copy_btn.add_theme_color_override("font_pressed_color", UITheme.COLOR_BRASS_BRIGHT)
	copy_btn.add_theme_color_override("font_outline_color", Color(0.02, 0.03, 0.05, 0.90))
	copy_btn.add_theme_constant_override("outline_size", 2)
	copy_btn.pressed.connect(func(): hud.open_settings_page("credits"))
	overlay.add_child(copy_btn)

	root_margin.add_child(v)


static func _build_title_buttons(hud: HUDController, overlay: Control) -> void:
	# Total width = 44 (left flank) + 8 + 400 (primary column) + 8 + 44 (right flank) = 504px
	var stack := VBoxContainer.new()
	stack.name = "JavaTitleButtonStack"
	stack.anchor_left = 0.5
	stack.anchor_right = 0.5
	stack.anchor_top = 0.46
	stack.anchor_bottom = 0.93
	stack.offset_left = -252.0
	stack.offset_right = 252.0
	stack.offset_top = 0.0
	stack.offset_bottom = 0.0
	stack.add_theme_constant_override("separation", 8)
	stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.add_child(stack)

	# Primary 1: Singleplayer / Play World (400x44 centered)
	var row_p1 := CenterContainer.new()
	row_p1.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud._title_continue_btn = Button.new()
	hud._title_continue_btn.name = "TitleSingleplayerButton"
	hud._title_continue_btn.text = "Singleplayer / Play World"
	hud._title_continue_btn.custom_minimum_size = Vector2(400.0, 44.0)
	UITheme.style_java_button(hud._title_continue_btn, false, 400.0, "primary")
	hud._title_continue_btn.pressed.connect(func():
		# First-time players have no worlds: skip the empty Select screen and go straight to Create.
		open_worlds_view(hud, singleplayer_entry_view(hud))
	)
	row_p1.add_child(hud._title_continue_btn)
	stack.add_child(row_p1)
	hud._title_worlds_btn = hud._title_continue_btn

	hud._title_continue_sub_lbl = Label.new()
	hud._title_continue_sub_lbl.visible = false
	row_p1.add_child(hud._title_continue_sub_lbl)

	# Primary 2: Proving Grounds (Tutorial) (400x44 centered)
	var row_p2 := CenterContainer.new()
	row_p2.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud._title_tutorial_btn = Button.new()
	hud._title_tutorial_btn.name = "TitleTutorialButton"
	hud._title_tutorial_btn.text = "Proving Grounds (Tutorial)"
	hud._title_tutorial_btn.custom_minimum_size = Vector2(400.0, 44.0)
	UITheme.style_java_button(hud._title_tutorial_btn, false, 400.0, "standard")
	hud._title_tutorial_btn.pressed.connect(func():
		if hud.has_method("start_tutorial_mode"):
			hud.call("start_tutorial_mode")
	)
	row_p2.add_child(hud._title_tutorial_btn)
	stack.add_child(row_p2)

	# Primary 3: Create New World & Hero (400x44 centered)
	var row_p3 := CenterContainer.new()
	row_p3.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud._title_new_btn = Button.new()
	hud._title_new_btn.name = "TitleCreateWorldHeroButton"
	hud._title_new_btn.text = "Create New World & Hero"
	hud._title_new_btn.custom_minimum_size = Vector2(400.0, 44.0)
	UITheme.style_java_button(hud._title_new_btn, false, 400.0, "standard")
	hud._title_new_btn.pressed.connect(func():
		open_worlds_view(hud, "create")
	)
	row_p3.add_child(hud._title_new_btn)
	stack.add_child(row_p3)
	hud._title_creator_btn = hud._title_new_btn

	# Larger vertical spacer (18px total between primary stack and bottom utility row; 8 + 10 = 18px)
	var util_spacer := Control.new()
	util_spacer.name = "JavaUtilityRowSpacer"
	util_spacer.custom_minimum_size = Vector2(0.0, 10.0)
	util_spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stack.add_child(util_spacer)

	# Bottom Utility Row: [44x44 Voice & Audio] [8px] [196x44 Settings...] [8px] [196x44 Credits & Legal] [8px] [44x44 Accessibility]
	var util_row := HBoxContainer.new()
	util_row.name = "JavaBottomUtilityRow"
	util_row.alignment = BoxContainer.ALIGNMENT_CENTER
	util_row.add_theme_constant_override("separation", 8)
	util_row.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var voice_btn := Button.new()
	voice_btn.name = "TitleVoiceAudioIconButton"
	voice_btn.text = ""
	voice_btn.tooltip_text = "Voices & Audio Settings"
	voice_btn.custom_minimum_size = Vector2(44.0, 44.0)
	UITheme.style_java_button(voice_btn, false, 44.0, "icon")
	voice_btn.add_child(_FlankVectorIcon.new("voice"))
	voice_btn.pressed.connect(func(): hud.open_settings_page("audio"))
	hud._title_voice_icon_btn = voice_btn
	util_row.add_child(voice_btn)

	hud._title_settings_btn = Button.new()
	hud._title_settings_btn.name = "TitleSettingsButton"
	hud._title_settings_btn.text = "Settings..."
	hud._title_settings_btn.custom_minimum_size = Vector2(196.0, 44.0)
	UITheme.style_java_button(hud._title_settings_btn, false, 196.0, "standard")
	hud._title_settings_btn.pressed.connect(func(): hud.open_settings_page("general"))
	util_row.add_child(hud._title_settings_btn)

	var cred_btn := Button.new()
	cred_btn.name = "TitleCreditsButton"
	cred_btn.text = "Credits & Legal"
	cred_btn.custom_minimum_size = Vector2(196.0, 44.0)
	UITheme.style_java_button(cred_btn, false, 196.0, "standard")
	cred_btn.pressed.connect(func(): hud.open_settings_page("credits"))
	hud._title_credits_btn = cred_btn
	util_row.add_child(cred_btn)

	var a11y_btn := Button.new()
	a11y_btn.name = "TitleAccessibilityIconButton"
	a11y_btn.text = ""
	a11y_btn.tooltip_text = "Accessibility & HUD Settings"
	a11y_btn.custom_minimum_size = Vector2(44.0, 44.0)
	UITheme.style_java_button(a11y_btn, false, 44.0, "icon")
	a11y_btn.add_child(_FlankVectorIcon.new("accessibility"))
	a11y_btn.pressed.connect(func(): hud.open_settings_page("general"))
	hud._title_accessibility_icon_btn = a11y_btn
	util_row.add_child(a11y_btn)

	stack.add_child(util_row)

	# Clean secondary split pair (196 | 8 | 196 = 400px): Multiplayer (Co-op) | Quit Game
	var extra_center := CenterContainer.new()
	extra_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var extra_row := HBoxContainer.new()
	extra_row.name = "JavaSecondaryUtilityRow"
	extra_row.add_theme_constant_override("separation", 8)

	hud._title_mp_btn = Button.new()
	hud._title_mp_btn.name = "TitleMultiplayerButton"
	hud._title_mp_btn.text = "Multiplayer (Co-op)"
	hud._title_mp_btn.custom_minimum_size = Vector2(196.0, 44.0)
	UITheme.style_java_button(hud._title_mp_btn, false, 196.0, "standard")
	hud._title_mp_btn.pressed.connect(func(): show_view(hud, "multiplayer"))
	extra_row.add_child(hud._title_mp_btn)

	hud._title_quit_btn = Button.new()
	hud._title_quit_btn.name = "TitleQuitButton"
	hud._title_quit_btn.text = "Quit Game"
	hud._title_quit_btn.custom_minimum_size = Vector2(196.0, 44.0)
	UITheme.style_java_button(hud._title_quit_btn, false, 196.0, "danger")
	hud._title_quit_btn.pressed.connect(func(): _on_title_quit_pressed(hud))
	extra_row.add_child(hud._title_quit_btn)

	extra_center.add_child(extra_row)
	stack.add_child(extra_center)

	# Minecraft-style "Sign in with Google" account bar directly on the downloaded app title screen
	var auth_client := AccountAuthClient.new()
	auth_client.name = "TitleAccountAuthClient"
	hud.add_child(auth_client)

	var acct_center := CenterContainer.new()
	acct_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var acct_btn := Button.new()
	acct_btn.name = "TitleGoogleSignInButton"
	acct_btn.custom_minimum_size = Vector2(400.0, 38.0)
	UITheme.style_java_button(acct_btn, false, 400.0, "standard")
	var refresh_acct_btn := func() -> void:
		if auth_client.is_signed_in():
			acct_btn.text = "Google Account: %s  (Sign Out)" % auth_client.get_display_name()
		else:
			acct_btn.text = "Sign in with Google  (Cloud Saves)"
	refresh_acct_btn.call()
	auth_client.device_code_ready.connect(func(code: String, _url: String):
		acct_btn.text = "Browser Opened (%s) — Waiting for Google..." % code
	)
	auth_client.auth_succeeded.connect(func(_user: Dictionary):
		refresh_acct_btn.call()
	)
	auth_client.signed_out.connect(func():
		refresh_acct_btn.call()
	)
	auth_client.auth_failed.connect(func(_err: String):
		if not auth_client.is_signed_in():
			acct_btn.text = "Sign in with Google  (Retry / Play Offline)"
	)
	acct_btn.pressed.connect(func():
		if auth_client.is_signed_in():
			auth_client.sign_out_local()
		else:
			acct_btn.text = "Connecting to Google Sign-In..."
			auth_client.begin_device_sign_in()
	)
	acct_center.add_child(acct_btn)
	stack.add_child(acct_center)


static func _on_title_quit_pressed(hud: HUDController) -> void:
	if not hud._title_quit_armed:
		hud._title_quit_armed = true
		hud._title_quit_btn.text = "Confirm Quit?"
		return
	if hud.world != null and hud.world.region_store != null:
		hud.world.region_store.flush_all_dirty()
	if hud.settings_system != null:
		hud.settings_system.save_settings()
	hud.get_tree().quit()


static func _build_creator_view(hud: HUDController, root_margin: VBoxContainer) -> void:
	var v := VBoxContainer.new()
	hud._start_view_creator = v
	v.visible = false
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 8)

	var cr_hdr := Label.new()
	cr_hdr.text = "CHARACTER CREATOR"
	cr_hdr.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UITheme.apply_display_font(cr_hdr, 16, UITheme.COLOR_BRASS_BRIGHT)
	v.add_child(cr_hdr)

	_build_creator_body_and_tabs(hud, v)

	var creator_scroll := ScrollContainer.new()
	creator_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	creator_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	creator_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var tabs_stack := VBoxContainer.new()
	tabs_stack.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	creator_scroll.add_child(tabs_stack)
	v.add_child(creator_scroll)

	_build_creator_tab_identity(hud, tabs_stack)
	_build_creator_tab_face(hud, tabs_stack)
	_build_creator_tab_build(hud, tabs_stack)
	_ensure_creator_dropdown_bounds(tabs_stack)
	_build_creator_footer(hud, v)
	root_margin.add_child(v)


static func _ensure_creator_dropdown_bounds(node: Node) -> void:
	if node is OptionButton:
		var opt := node as OptionButton
		opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		opt.fit_to_longest_item = false
		opt.clip_text = true
		opt.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		opt.custom_minimum_size = Vector2(maxf(opt.custom_minimum_size.x, 120.0), maxf(opt.custom_minimum_size.y, 34.0))
	for child in node.get_children():
		_ensure_creator_dropdown_bounds(child)


static func _build_creator_body_and_tabs(hud: HUDController, v: VBoxContainer) -> void:
	var body_row := HBoxContainer.new()
	body_row.add_theme_constant_override("separation", 8)
	hud._male_toggle_btn = Button.new()
	hud._male_toggle_btn.text = "● MALE"
	hud._male_toggle_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hud._male_toggle_btn.custom_minimum_size = Vector2(0.0, 44.0)
	hud._male_toggle_btn.pressed.connect(func(): select_creator_body_type(hud, "male"))
	body_row.add_child(hud._male_toggle_btn)

	hud._female_toggle_btn = Button.new()
	hud._female_toggle_btn.text = "○ FEMALE"
	hud._female_toggle_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hud._female_toggle_btn.custom_minimum_size = Vector2(0.0, 44.0)
	hud._female_toggle_btn.pressed.connect(func(): select_creator_body_type(hud, "female"))
	body_row.add_child(hud._female_toggle_btn)
	v.add_child(body_row)

	var tab_bar := HBoxContainer.new()
	tab_bar.add_theme_constant_override("separation", 6)
	hud._creator_tab_buttons.clear()
	hud._creator_tab_containers.clear()
	for pair: Array in [["identity", "1. Identity"], ["face", "2. Face & Hair"], ["build", "3. Build & Gear"]]:
		var tid: String = String(pair[0])
		var tb := Button.new()
		tb.text = String(pair[1])
		tb.clip_text = true
		tb.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		tb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tb.custom_minimum_size = Vector2(0.0, 44.0)
		var cap_tid: String = tid
		tb.pressed.connect(func(): select_creator_tab(hud, cap_tid))
		tab_bar.add_child(tb)
		hud._creator_tab_buttons[tid] = tb
	v.add_child(tab_bar)
	v.add_child(HSeparator.new())


static func _build_creator_tab_identity(hud: HUDController, tabs_stack: VBoxContainer) -> void:
	var tab := VBoxContainer.new()
	tab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tab.add_theme_constant_override("separation", 8)

	var vlbl := Label.new()
	vlbl.text = "Character Model Variant:"
	tab.add_child(vlbl)
	var var_row := HBoxContainer.new()
	var_row.add_theme_constant_override("separation", 6)
	hud._creator_variant_opt = OptionButton.new()
	hud._creator_variant_opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hud._creator_variant_opt.item_selected.connect(func(_idx: int):
		_on_creator_variant_selected(hud)
	)
	var_row.add_child(hud._creator_variant_opt)
	hud._creator_randomize_btn = Button.new()
	hud._creator_randomize_btn.text = "Randomize"
	hud._creator_randomize_btn.pressed.connect(func():
		randomize_character_look(hud)
	)
	var_row.add_child(hud._creator_randomize_btn)
	tab.add_child(var_row)

	var clbl := Label.new()
	clbl.text = "Culture & Origin Attire:"
	tab.add_child(clbl)
	hud.start_culture_opt = OptionButton.new()
	for c in GameCatalog.CULTURAL_NAME_POOLS.keys():
		hud.start_culture_opt.add_item(String(c))
	hud.start_culture_opt.item_selected.connect(func(_idx: int):
		refresh_culture(hud)
		apply_live_preview(hud)
	)
	tab.add_child(hud.start_culture_opt)

	hud.start_attire_label = Label.new()
	hud.start_attire_label.add_theme_color_override("font_color", UITheme.COLOR_BRASS_BRIGHT)
	tab.add_child(hud.start_attire_label)

	var name_row := HBoxContainer.new()
	name_row.add_theme_constant_override("separation", 6)
	hud.start_name_edit = LineEdit.new()
	hud.start_name_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hud.start_name_edit.placeholder_text = "Character Name"
	UITheme.style_java_input(hud.start_name_edit, false)
	name_row.add_child(hud.start_name_edit)
	var rand_name_btn := Button.new()
	rand_name_btn.text = "Random"
	rand_name_btn.pressed.connect(func():
		refresh_culture(hud)
		apply_live_preview(hud)
	)
	name_row.add_child(rand_name_btn)
	tab.add_child(name_row)

	var jlbl := Label.new()
	jlbl.text = "Starting Job & Workstation:"
	tab.add_child(jlbl)
	hud.start_job_opt = OptionButton.new()
	for i in range(WorldCreationPanelScript.STARTING_JOBS.size()):
		var jd: Dictionary = WorldCreationPanelScript.STARTING_JOBS[i]
		hud.start_job_opt.add_item("%s (%s)" % [String(jd["label"]), String(jd["station"])])
		hud.start_job_opt.set_item_metadata(i, String(jd["id"]))
	hud.start_job_opt.selected = 0
	hud.start_job_opt.item_selected.connect(func(_idx: int):
		var jid: String = _get_selected_job_id(hud)
		if hud.world_creation_panel != null:
			hud.world_creation_panel.set_selected_job_id(jid)
		sync_world_hero_summary(hud)
	)
	tab.add_child(hud.start_job_opt)

	var rlbl := Label.new()
	rlbl.text = "Bloodline Race:"
	tab.add_child(rlbl)
	hud.start_race_opt = OptionButton.new()
	for r in GameCatalog.RACE_WEIGHTS:
		hud.start_race_opt.add_item(String(r["name"]))
	hud.start_race_opt.item_selected.connect(func(_idx: int):
		refresh_race_lineage(hud)
		if hud.player != null:
			hud.player.dragonborn_variant_idx = randi() % GameCatalog.DRAGONBORN_SUBTLE_VARIANTS.size()
		apply_live_preview(hud)
	)
	tab.add_child(hud.start_race_opt)

	hud.start_race_lineage_label = Label.new()
	hud.start_race_lineage_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hud.start_race_lineage_label.add_theme_color_override("font_color", UITheme.COLOR_TEXT_SECONDARY)
	tab.add_child(hud.start_race_lineage_label)

	var voice_lbl := Label.new()
	voice_lbl.text = "Character Voice (Real-Life Human Actor / Custom):"
	tab.add_child(voice_lbl)
	var voice_row := HBoxContainer.new()
	voice_row.add_theme_constant_override("separation", 6)
	var voice_opt := OptionButton.new()
	voice_opt.name = "CreatorVoiceProfileOption"
	voice_opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var v_ids: Array[String] = []
	for pid: String in SettingsSystem.PLAYER_VOICE_PROFILES:
		v_ids.append(pid)
		voice_opt.add_item(pid.replace("_", " ").capitalize())
	if hud.settings_system != null:
		voice_opt.selected = maxi(0, v_ids.find(hud.settings_system.player_voice_profile))
	voice_opt.item_selected.connect(func(idx: int):
		if idx >= 0 and idx < v_ids.size() and hud.settings_system != null:
			hud.settings_system.player_voice_profile = v_ids[idx]
			hud._apply_settings_now()
			UITheme.play_ui_sfx("click", voice_opt)
	)
	voice_row.add_child(voice_opt)
	var vprev_btn := Button.new()
	vprev_btn.name = "CreatorVoicePreviewButton"
	vprev_btn.text = "▶ Preview"
	UITheme.style_java_button(vprev_btn, hud.settings_system != null and hud.settings_system.high_contrast_hud, 88.0, "standard")
	vprev_btn.pressed.connect(func():
		UITheme.play_ui_sfx("click", vprev_btn)
		if hud.dialogue_system != null and hud.settings_system != null:
			if hud.settings_system.player_voice_profile == "custom_user" and hud.dialogue_system.has_method("preview_custom_voice"):
				hud.dialogue_system.call("preview_custom_voice")
			elif hud.dialogue_system.has_method("preview_player_voice"):
				hud.dialogue_system.call("preview_player_voice", hud.settings_system.player_voice_profile)
	)
	voice_row.add_child(vprev_btn)
	tab.add_child(voice_row)

	var slbl := Label.new()
	slbl.text = "World Seed:"
	tab.add_child(slbl)
	var seed_row := HBoxContainer.new()
	seed_row.add_theme_constant_override("separation", 6)
	hud.start_seed_edit = LineEdit.new()
	hud.start_seed_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hud.start_seed_edit.placeholder_text = "Leave blank for a random seed"
	hud.start_seed_edit.text = str(WorldManager.DEFAULT_WORLD_SEED)
	UITheme.style_java_input(hud.start_seed_edit, false)
	seed_row.add_child(hud.start_seed_edit)
	var rnd_seed_btn := Button.new()
	rnd_seed_btn.text = "Random"
	rnd_seed_btn.pressed.connect(func():
		if hud.start_seed_edit != null:
			hud.start_seed_edit.text = str(randi_range(100000, 999999999))
	)
	seed_row.add_child(rnd_seed_btn)
	tab.add_child(seed_row)

	tabs_stack.add_child(tab)
	hud._creator_tab_containers["identity"] = tab


static func _build_creator_tab_face(hud: HUDController, tabs_stack: VBoxContainer) -> void:
	var tab := VBoxContainer.new()
	tab.visible = false
	tab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tab.add_theme_constant_override("separation", 8)

	var flbl := Label.new()
	flbl.text = "Face Preset & Facial Features:"
	tab.add_child(flbl)
	hud.start_face_opt = OptionButton.new()
	for f in GameCatalog.HOGWARTS_FACE_PRESETS.keys():
		hud.start_face_opt.add_item(String(f))
	hud.start_face_opt.item_selected.connect(func(_i): apply_live_preview(hud))
	tab.add_child(hud.start_face_opt)

	hud.start_feature_opt = OptionButton.new()
	for ff in GameCatalog.FACIAL_FEATURES_AND_PIERCINGS:
		hud.start_feature_opt.add_item(ff)
	hud.start_feature_opt.item_selected.connect(func(_i): apply_live_preview(hud))
	tab.add_child(hud.start_feature_opt)

	var eye_skin_lbl := Label.new()
	eye_skin_lbl.text = "Eye Color & Melanin Skin Tone:"
	tab.add_child(eye_skin_lbl)
	hud.start_eye_opt = OptionButton.new()
	for e in GameCatalog.EYE_COLORS.keys():
		hud.start_eye_opt.add_item(String(e))
	hud.start_eye_opt.item_selected.connect(func(_i): apply_live_preview(hud))
	tab.add_child(hud.start_eye_opt)

	hud.start_skin_opt = OptionButton.new()
	for s in GameCatalog.ARK_ANIME_SKIN_TONES.keys():
		hud.start_skin_opt.add_item(String(s))
	hud.start_skin_opt.item_selected.connect(func(_i): apply_live_preview(hud))
	tab.add_child(hud.start_skin_opt)

	var hair_lbl := Label.new()
	hair_lbl.text = "Hairstyle & Hair Color:"
	tab.add_child(hair_lbl)
	hud.start_hair_style_opt = OptionButton.new()
	for hs in GameCatalog.HAIR_STYLES:
		hud.start_hair_style_opt.add_item(hs)
	hud.start_hair_style_opt.item_selected.connect(func(_i): apply_live_preview(hud))
	tab.add_child(hud.start_hair_style_opt)

	hud.start_hair_opt = OptionButton.new()
	for h in GameCatalog.ARK_ANIME_HAIR_COLORS.keys():
		hud.start_hair_opt.add_item(String(h))
	hud.start_hair_opt.item_selected.connect(func(_i): apply_live_preview(hud))
	tab.add_child(hud.start_hair_opt)

	tabs_stack.add_child(tab)
	hud._creator_tab_containers["face"] = tab


static func _build_creator_tab_build(hud: HUDController, tabs_stack: VBoxContainer) -> void:
	var tab := VBoxContainer.new()
	tab.visible = false
	tab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tab.add_theme_constant_override("separation", 8)

	var elbl := Label.new()
	elbl.text = "Body Build, Outfit Palette & Headgear:"
	tab.add_child(elbl)
	hud.start_build_opt = OptionButton.new()
	for b in GameCatalog.ARK_ANIME_BUILD_PRESETS.keys():
		hud.start_build_opt.add_item(String(b))
	hud.start_build_opt.item_selected.connect(func(_i): apply_live_preview(hud))
	tab.add_child(hud.start_build_opt)

	hud.start_palette_opt = OptionButton.new()
	for p in GameCatalog.OUTFIT_PALETTES.keys():
		hud.start_palette_opt.add_item(String(p))
	hud.start_palette_opt.item_selected.connect(func(_i): apply_live_preview(hud))
	tab.add_child(hud.start_palette_opt)

	hud.start_headgear_opt = OptionButton.new()
	for g in GameCatalog.STARTER_HEADGEAR:
		hud.start_headgear_opt.add_item(g)
	hud.start_headgear_opt.item_selected.connect(func(_i): apply_live_preview(hud))
	tab.add_child(hud.start_headgear_opt)

	var card_lbl := Label.new()
	card_lbl.text = "3D Starter Attire Preview & Hero Turntable:"
	tab.add_child(card_lbl)
	hud.start_asset_card = hud._create_asset_card(tab, "att_01", Vector2(184.0, 184.0))

	var rot_lbl := Label.new()
	rot_lbl.text = "3D Hero Preview Rotation (-180° to +180°):"
	tab.add_child(rot_lbl)
	hud.start_rotate_slider = HSlider.new()
	hud.start_rotate_slider.min_value = -180.0
	hud.start_rotate_slider.max_value = 180.0
	hud.start_rotate_slider.value = 0.0
	hud.start_rotate_slider.value_changed.connect(func(val: float):
		if hud.player != null:
			hud.player.set_preview_rotation(val)
	)
	tab.add_child(hud.start_rotate_slider)

	tabs_stack.add_child(tab)
	hud._creator_tab_containers["build"] = tab


static func _build_creator_footer(hud: HUDController, v: VBoxContainer) -> void:
	v.add_child(HSeparator.new())
	var note := Label.new()
	note.text = "Begin as Unawakened Mortal — discover Unknown Pathway Shrines [E] in the world."
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.add_theme_font_size_override("font_size", 11)
	note.add_theme_color_override("font_color", UITheme.COLOR_TEXT_SECONDARY)
	v.add_child(note)

	var cr_foot := HBoxContainer.new()
	cr_foot.add_theme_constant_override("separation", 8)
	hud._creator_back_btn = Button.new()
	hud._creator_back_btn.text = "Back"
	hud._creator_back_btn.custom_minimum_size = Vector2(136.0, 48.0)
	UITheme.style_java_button(hud._creator_back_btn, false, 136.0, "standard")
	hud._creator_back_btn.pressed.connect(func(): open_worlds_view(hud, "create"))
	cr_foot.add_child(hud._creator_back_btn)

	hud._creator_enter_btn = Button.new()
	hud._creator_enter_btn.text = "Done · World Setup"
	hud._creator_enter_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hud._creator_enter_btn.custom_minimum_size = Vector2(0.0, 48.0)
	UITheme.style_java_button(hud._creator_enter_btn, false, 0.0, "primary")
	hud._creator_enter_btn.pressed.connect(func():
		apply_live_preview(hud)
		open_worlds_view(hud, "create")
	)
	cr_foot.add_child(hud._creator_enter_btn)
	v.add_child(cr_foot)


static func _build_multiplayer_view(hud: HUDController, root_margin: VBoxContainer) -> void:
	var v := VBoxContainer.new()
	hud._start_view_multiplayer = v
	v.visible = false
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 8)

	var mp_hdr := Label.new()
	mp_hdr.text = "DIRECT CO-OP ROOMS"
	mp_hdr.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UITheme.apply_display_font(mp_hdr, 16, UITheme.COLOR_BRASS_BRIGHT)
	v.add_child(mp_hdr)

	hud._mp_status_panel = PanelContainer.new()
	hud._mp_status_label = Label.new()
	hud._mp_status_label.text = "Session: OFFLINE_SOLO"
	hud._mp_status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hud._mp_status_panel.add_child(hud._mp_status_label)
	v.add_child(hud._mp_status_panel)

	var mp_scroll := ScrollContainer.new()
	mp_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mp_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	mp_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var mp_v := VBoxContainer.new()
	mp_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mp_v.add_theme_constant_override("separation", 8)
	_build_mp_host_join_controls(hud, mp_v)
	mp_scroll.add_child(mp_v)
	v.add_child(mp_scroll)

	v.add_child(HSeparator.new())
	var mp_foot := HBoxContainer.new()
	mp_foot.add_theme_constant_override("separation", 8)
	hud._mp_back_btn = Button.new()
	hud._mp_back_btn.text = "Back to Title"
	hud._mp_back_btn.custom_minimum_size = Vector2(136.0, 48.0)
	hud._mp_back_btn.pressed.connect(func(): show_view(hud, "title"))
	mp_foot.add_child(hud._mp_back_btn)

	hud._mp_enter_world_btn = Button.new()
	hud._mp_enter_world_btn.text = "Enter World (Co-op Ready)"
	hud._mp_enter_world_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hud._mp_enter_world_btn.custom_minimum_size = Vector2(0.0, 48.0)
	hud._mp_enter_world_btn.pressed.connect(func(): confirm_starter(hud))
	mp_foot.add_child(hud._mp_enter_world_btn)
	v.add_child(mp_foot)
	root_margin.add_child(v)


static func _build_mp_host_join_controls(hud: HUDController, mp_v: VBoxContainer) -> void:
	var host_hdr := Label.new()
	host_hdr.text = "HOST CO-OP ROOM (WebSocket Port 9050):"
	host_hdr.add_theme_color_override("font_color", UITheme.COLOR_BRASS_BRIGHT)
	mp_v.add_child(host_hdr)

	var host_row := HBoxContainer.new()
	host_row.add_theme_constant_override("separation", 8)
	hud._mp_host_btn = Button.new()
	hud._mp_host_btn.text = "Host Co-op Room"
	hud._mp_host_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hud._mp_host_btn.custom_minimum_size = Vector2(0.0, 44.0)
	hud._mp_host_btn.pressed.connect(func():
		if hud.crossplay != null:
			var code: String = hud.crossplay.host_online_crossplay_session(9050, true)
			var hidden: bool = hud.settings_system != null and hud.settings_system.streamer_privacy_mode
			if hud.room_code_label != null:
				hud.room_code_label.text = "Hosting Room: %s" % ("[HIDDEN · STREAMER MODE]" if hidden else code)
			refresh_mp_state(hud)
	)
	host_row.add_child(hud._mp_host_btn)

	hud._mp_copy_btn = Button.new()
	hud._mp_copy_btn.text = "Copy Code"
	hud._mp_copy_btn.custom_minimum_size = Vector2(108.0, 44.0)
	hud._mp_copy_btn.disabled = true
	hud._mp_copy_btn.pressed.connect(func():
		if hud.crossplay != null and not hud.crossplay.active_room_code.is_empty():
			DisplayServer.clipboard_set(hud.crossplay.active_room_code)
			hud.push_log("Room code copied to clipboard.")
	)
	host_row.add_child(hud._mp_copy_btn)
	mp_v.add_child(host_row)
	mp_v.add_child(HSeparator.new())

	var join_hdr := Label.new()
	join_hdr.text = "JOIN VIA ROOM CODE:"
	join_hdr.add_theme_color_override("font_color", UITheme.COLOR_BRASS_BRIGHT)
	mp_v.add_child(join_hdr)

	hud._mp_host_edit = LineEdit.new()
	hud._mp_host_edit.placeholder_text = "Host / IP (e.g. 127.0.0.1)"
	hud._mp_host_edit.text = "127.0.0.1"
	UITheme.style_java_input(hud._mp_host_edit, false)
	mp_v.add_child(hud._mp_host_edit)

	hud._mp_code_edit = LineEdit.new()
	hud._mp_code_edit.placeholder_text = "Room Code (e.g. TAROS-...)"
	UITheme.style_java_input(hud._mp_code_edit, false)
	mp_v.add_child(hud._mp_code_edit)

	var join_act_row := HBoxContainer.new()
	join_act_row.add_theme_constant_override("separation", 8)
	hud._mp_join_btn = Button.new()
	hud._mp_join_btn.text = "Join Room"
	hud._mp_join_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hud._mp_join_btn.custom_minimum_size = Vector2(0.0, 44.0)
	hud._mp_join_btn.pressed.connect(func(): _on_join_room_pressed(hud))
	join_act_row.add_child(hud._mp_join_btn)

	hud._mp_disconnect_btn = Button.new()
	hud._mp_disconnect_btn.text = "Disconnect"
	hud._mp_disconnect_btn.custom_minimum_size = Vector2(124.0, 44.0)
	hud._mp_disconnect_btn.disabled = true
	hud._mp_disconnect_btn.pressed.connect(func():
		if hud.crossplay != null:
			hud.crossplay.disconnect_session()
			refresh_mp_state(hud)
			hud.push_log("Disconnected from online co-op session.")
	)
	join_act_row.add_child(hud._mp_disconnect_btn)
	mp_v.add_child(join_act_row)

	_build_mp_unavailable_modes(hud, mp_v)


static func _on_join_room_pressed(hud: HUDController) -> void:
	if hud.crossplay == null:
		return
	var disp_name: String = hud.start_name_edit.text.strip_edges() if hud.start_name_edit != null and not hud.start_name_edit.text.strip_edges().is_empty() else (hud.progression.character_name if hud.progression != null else "Traveler")
	var ok: bool = hud.crossplay.join_online_crossplay_session(
		hud._mp_host_edit.text.strip_edges(),
		hud._mp_code_edit.text.strip_edges(),
		disp_name,
		9050,
		true
	)
	hud.push_log("Join Room [%s]: %s" % [hud._mp_host_edit.text.strip_edges(), "Connected" if ok else "Check Host/Code"])
	refresh_mp_state(hud)


static func _build_mp_unavailable_modes(hud: HUDController, mp_v: VBoxContainer) -> void:
	mp_v.add_child(HSeparator.new())
	var unimpl_hdr := Label.new()
	unimpl_hdr.text = "ONLINE SERVICES:"
	unimpl_hdr.add_theme_font_size_override("font_size", 11)
	unimpl_hdr.add_theme_color_override("font_color", UITheme.COLOR_TEXT_SECONDARY)
	mp_v.add_child(unimpl_hdr)

	hud._mp_unimplemented_cards.clear()
	hud._mp_unimplemented_badges.clear()
	for mode_title: String in ["Public Matchmaking", "Cloud Realms"]:
		var row_card := PanelContainer.new()
		UITheme.style_panel(row_card, false, UITheme.COLOR_TEXT_DISABLED, false, 8, 6)
		hud._mp_unimplemented_cards.append(row_card)
		var r_box := HBoxContainer.new()
		r_box.add_theme_constant_override("separation", 8)

		var dead_btn := Button.new()
		dead_btn.text = mode_title
		dead_btn.disabled = true
		dead_btn.focus_mode = Control.FOCUS_NONE
		dead_btn.custom_minimum_size = Vector2(156.0, 44.0)
		dead_btn.clip_text = true
		r_box.add_child(dead_btn)

		var badge_lbl := Label.new()
		badge_lbl.text = "Use Direct Co-op Room Code"
		badge_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		badge_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		badge_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		badge_lbl.add_theme_font_size_override("font_size", 11)
		badge_lbl.add_theme_color_override("font_color", UITheme.COLOR_TEXT_DISABLED)
		r_box.add_child(badge_lbl)
		hud._mp_unimplemented_badges.append(badge_lbl)

		row_card.add_child(r_box)
		mp_v.add_child(row_card)


static func sync_start_panel_backdrop(hud: HUDController) -> void:
	if hud.start_panel == null:
		return
	var hc: bool = hud.settings_system != null and hud.settings_system.high_contrast_hud
	if hud._start_active_view == "title":
		# Full-bleed un-scrimmed sunlit panorama on Title Screen!
		hud.start_panel.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
		hud.start_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	else:
		UITheme.style_panel(hud.start_panel, true, UITheme.COLOR_BRASS, hc, 14, 12)
		hud.start_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	if hud._start_view_title != null:
		var ov: Control = hud._start_view_title.get_node_or_null("TitleJavaOverlay") as Control
		if ov != null:
			ov.visible = hud.start_panel.visible and not hud.game_started and hud._start_active_view == "title"
	if not hud.game_started and hud.player != null and hud.player.avatar_root != null:
		var on_title_view: bool = hud.start_panel.visible and hud._start_active_view == "title" and (hud.world_creation_panel == null or not hud.world_creation_panel.visible)
		hud.player.avatar_root.visible = not on_title_view


static func show_view(hud: HUDController, view_id: String) -> void:
	hud._start_active_view = view_id if view_id in ["title", "creator", "multiplayer"] else "title"
	hud._title_quit_armed = false
	if hud._title_quit_btn != null:
		hud._title_quit_btn.text = "Quit Game"
	if hud.start_panel != null:
		hud.start_panel.visible = true
	if hud.world_creation_panel != null:
		hud.world_creation_panel.visible = false
	if hud._start_view_title != null:
		hud._start_view_title.visible = (hud._start_active_view == "title")
	if hud._start_view_creator != null:
		hud._start_view_creator.visible = (hud._start_active_view == "creator")
	if hud._start_view_multiplayer != null:
		hud._start_view_multiplayer.visible = (hud._start_active_view == "multiplayer")
	sync_start_panel_backdrop(hud)
	if hud._start_active_view == "title":
		refresh_title_state(hud)
		if hud._title_continue_btn != null and hud._title_continue_btn.is_inside_tree():
			hud._title_continue_btn.grab_focus()
	elif hud._start_active_view == "creator":
		populate_character_variants(hud)
		sync_body_type_pills(hud)
		sync_creator_tab_pills(hud)
		if hud._male_toggle_btn != null and hud._male_toggle_btn.is_inside_tree():
			hud._male_toggle_btn.grab_focus()
	elif hud._start_active_view == "multiplayer":
		refresh_mp_state(hud)
		if hud._mp_host_btn != null and hud._mp_host_btn.is_inside_tree():
			hud._mp_host_btn.grab_focus()
	hud._sync_gameplay_hud_visibility()


## Returns "select" when at least one saved world exists, otherwise "create" (F9 onboarding fix).
static func singleplayer_entry_view(hud: HUDController) -> String:
	if hud == null or hud.save_manager == null:
		return "create"
	return "select" if not hud.save_manager.get_latest_slot().is_empty() else "create"


static func open_worlds_view(hud: HUDController, sub_view: String = "select") -> void:
	hud._title_quit_armed = false
	if hud._title_quit_btn != null:
		hud._title_quit_btn.text = "Quit Game"
	if hud.start_panel != null:
		hud.start_panel.visible = false
	sync_start_panel_backdrop(hud)
	if hud.world_creation_panel != null:
		hud.world_creation_panel.bind_voice_context(hud.settings_system, hud.dialogue_system)
		hud.world_creation_panel.refresh_saved_worlds(hud.save_manager)
		if hud.start_seed_edit != null and not hud.start_seed_edit.text.strip_edges().is_empty():
			hud.world_creation_panel.set_seed_text(hud.start_seed_edit.text.strip_edges())
		sync_world_hero_summary(hud)
		hud.world_creation_panel.show_view(sub_view)
		hud.world_creation_panel.visible = true
	hud._sync_gameplay_hud_visibility()


static func refresh_title_state(hud: HUDController) -> void:
	var latest_slot: String = hud.save_manager.get_latest_slot() if hud.save_manager != null else ""
	var has_save: bool = not latest_slot.is_empty()
	if hud._title_continue_btn != null:
		hud._title_continue_btn.disabled = false
		hud._title_continue_btn.text = "Singleplayer / Play World"
		hud._title_continue_btn.tooltip_text = ("Select World · Latest save: %s" % latest_slot.capitalize()) if has_save else "Select or create a singleplayer world"
	if hud._title_continue_sub_lbl != null:
		hud._title_continue_sub_lbl.text = ("Resume latest save (%s slot)" % latest_slot.capitalize()) if has_save else "Create a new world and begin your adventure"
	refresh_mp_state(hud)


static func refresh_mp_state(hud: HUDController) -> void:
	var mode: String = hud.crossplay.network_mode if hud.crossplay != null else "OFFLINE_SOLO"
	var code: String = hud.crossplay.active_room_code if hud.crossplay != null else ""
	var hide_code: bool = hud.settings_system != null and hud.settings_system.streamer_privacy_mode
	var connected: bool = (mode != "OFFLINE_SOLO")
	if hud._mp_status_label != null:
		if not connected:
			hud._mp_status_label.text = "Session: OFFLINE_SOLO — Host or join a Co-op Room below."
		else:
			var disp_code: String = "[HIDDEN]" if hide_code else code
			var peers_cnt: int = hud.crossplay.connected_peers.size() if hud.crossplay != null else 0
			hud._mp_status_label.text = "Session: %s · Room: %s · %d Peer(s)" % [mode, disp_code, peers_cnt]
	if hud._mp_copy_btn != null:
		hud._mp_copy_btn.disabled = code.is_empty()
	if hud._mp_disconnect_btn != null:
		hud._mp_disconnect_btn.disabled = not connected


static func select_creator_body_type(hud: HUDController, new_type: String) -> void:
	if hud.player != null:
		hud.player.set_body_type(new_type)
	sync_body_type_pills(hud)
	apply_live_preview(hud)


static func sync_body_type_pills(hud: HUDController) -> void:
	var hc: bool = hud.settings_system != null and hud.settings_system.high_contrast_hud
	var cur_body: String = hud.player.body_type if hud.player != null else "male"
	var is_male: bool = (cur_body != "female")
	if hud._male_toggle_btn != null:
		hud._male_toggle_btn.text = "● MALE" if is_male else "○ MALE"
		UITheme.style_pill(hud._male_toggle_btn, UITheme.COLOR_BRASS_BRIGHT if is_male else UITheme.COLOR_BRASS, UITheme.COLOR_SLATE, hc, is_male, 6)
	if hud._female_toggle_btn != null:
		hud._female_toggle_btn.text = "● FEMALE" if not is_male else "○ FEMALE"
		UITheme.style_pill(hud._female_toggle_btn, UITheme.COLOR_VIOLET if not is_male else UITheme.COLOR_BRASS, UITheme.COLOR_SLATE, hc, not is_male, 6)


static func select_creator_tab(hud: HUDController, tab_id: String) -> void:
	hud._creator_active_tab = tab_id if hud._creator_tab_containers.has(tab_id) else "identity"
	for k in hud._creator_tab_containers.keys():
		var cont: Control = hud._creator_tab_containers[k] as Control
		if cont != null:
			cont.visible = (String(k) == hud._creator_active_tab)
	sync_creator_tab_pills(hud)


static func sync_creator_tab_pills(hud: HUDController) -> void:
	var hc: bool = hud.settings_system != null and hud.settings_system.high_contrast_hud
	var tab_labels := {"identity": "1. Identity", "face": "2. Face & Hair", "build": "3. Build & Gear"}
	for k in hud._creator_tab_buttons.keys():
		var tb: Button = hud._creator_tab_buttons[k] as Button
		if tb != null:
			var is_sel: bool = (String(k) == hud._creator_active_tab)
			tb.text = String(tab_labels.get(k, String(k)))
			UITheme.style_java_tab_button(tb, is_sel, hc)


static func apply_live_preview(hud: HUDController) -> void:
	if hud.player == null or hud.start_face_opt == null:
		return
	var face_key: String = hud.start_face_opt.get_item_text(hud.start_face_opt.selected)
	var feat_key: String = hud.start_feature_opt.get_item_text(hud.start_feature_opt.selected)
	var eye_key: String = hud.start_eye_opt.get_item_text(hud.start_eye_opt.selected)
	var skin_key: String = hud.start_skin_opt.get_item_text(hud.start_skin_opt.selected)
	var hair_style: String = hud.start_hair_style_opt.get_item_text(hud.start_hair_style_opt.selected)
	var hair_key: String = hud.start_hair_opt.get_item_text(hud.start_hair_opt.selected)
	var build_key: String = hud.start_build_opt.get_item_text(hud.start_build_opt.selected)
	var pal_key: String = hud.start_palette_opt.get_item_text(hud.start_palette_opt.selected)
	var gear_key: String = hud.start_headgear_opt.get_item_text(hud.start_headgear_opt.selected)
	var race_key: String = hud.start_race_opt.get_item_text(hud.start_race_opt.selected)
	var cur_body: String = hud.player.body_type
	hud.player.apply_full_appearance({
		"body_type": cur_body,
		"state": {
			"face_key": face_key, "facial_feature": feat_key, "eye_key": eye_key,
			"skin_key": skin_key, "hair_style": hair_style, "hair_col_key": hair_key,
			"build_key": build_key, "palette_key": pal_key, "headgear": gear_key,
			"race": race_key, "body_type": cur_body
		},
		"face": GameCatalog.HOGWARTS_FACE_PRESETS[face_key],
		"facial_feature": feat_key,
		"eye_color": GameCatalog.EYE_COLORS[eye_key],
		"skin": GameCatalog.ARK_ANIME_SKIN_TONES[skin_key],
		"hair_style": hair_style,
		"hair_color": GameCatalog.ARK_ANIME_HAIR_COLORS[hair_key],
		"build": GameCatalog.ARK_ANIME_BUILD_PRESETS[build_key],
		"palette": GameCatalog.OUTFIT_PALETTES[pal_key],
		"headgear": gear_key,
		"race": race_key
	})


static func refresh_culture(hud: HUDController) -> void:
	var cult: String = hud.start_culture_opt.get_item_text(hud.start_culture_opt.selected)
	var id: Dictionary = GameCatalog.random_cultural_identity(cult)
	hud.start_name_edit.text = String(id["name"])
	hud.start_attire_label.text = "Native Starter Attire: %s" % id["attire"]
	if hud.start_asset_card != null:
		var attire_id: String = Asset3DSpecRegistry.find_asset_id_by_source_name(String(id["attire"]))
		if not attire_id.is_empty():
			hud.start_asset_card.set_asset(attire_id)


static func refresh_race_lineage(hud: HUDController) -> void:
	var r: Dictionary = GameCatalog.RACE_WEIGHTS[hud.start_race_opt.selected] as Dictionary
	hud.start_race_lineage_label.text = String(r.get("lineage", "Ancient bloodline of the Fifth Epoch."))


static func continue_saved(hud: HUDController) -> void:
	if hud.save_manager == null or hud.save_manager.get_latest_slot().is_empty():
		hud.push_log("No save file found — create a hero in Create New World.")
		refresh_title_state(hud)
		return
	if hud.player != null and hud.player.appearance_state.is_empty():
		apply_live_preview(hud)
	if not hud.save_manager.load_game(""):
		return
	_enter_gameplay(hud)
	if hud.core_loop != null:
		hud.core_loop.resume()
	if hud._sync_settings_ui.is_valid():
		hud._sync_settings_ui.call()
	hud.push_log("Welcome back, %s! Press [N] Constellation or [Esc] Menu." % hud.progression.character_name)


static func confirm_starter(hud: HUDController) -> void:
	var cult: String = hud.start_culture_opt.get_item_text(hud.start_culture_opt.selected)
	var cult_entry: Dictionary = GameCatalog.CULTURAL_NAME_POOLS[cult] as Dictionary
	var attire: String = String(cult_entry["attire"])
	var race_data: Dictionary = GameCatalog.RACE_WEIGHTS[hud.start_race_opt.selected] as Dictionary
	var chosen_name: String = hud.start_name_edit.text.strip_edges()
	if chosen_name.is_empty():
		chosen_name = "Traveler"

	if hud.world != null and hud.start_seed_edit != null:
		var seed_raw: String = hud.start_seed_edit.text.strip_edges()
		if not seed_raw.is_empty():
			var parsed_seed: int = int(seed_raw) if seed_raw.is_valid_int() else absi(seed_raw.hash())
			if parsed_seed != hud.world.world_seed:
				hud.world.set_world_seed(parsed_seed, "default")
				hud._minimap_dirty = true

	var job_id: String = _get_selected_job_id(hud)
	var job_label: String = "Blacksmith"
	for jd: Dictionary in WorldCreationPanelScript.STARTING_JOBS:
		if String(jd["id"]) == job_id:
			job_label = String(jd["label"])
			break
	hud.progression.apply_character_profile({
		"name": chosen_name, "culture": cult, "attire": attire,
		"race": race_data["name"], "hp_bonus": race_data["hp_bonus"],
		"spirit_bonus": race_data["spirit_bonus"], "pathway": "Unawakened Mortal", "line_of_work": job_label
	})
	var main_root: Node = hud.get_parent()
	if main_root != null:
		var jcs: Node = main_root.get_node_or_null("JobCraftingSystem")
		if jcs != null and jcs.has_method("select_starting_job"):
			jcs.call("select_starting_job", job_id)
	if hud.racial != null:
		hud.racial.set_character_race(String(race_data["name"]))
	apply_live_preview(hud)
	_enter_gameplay(hud)
	if hud.story_system != null and hud.story_system.has_method("reset_for_new_game"):
		hud.story_system.reset_for_new_game()
	if hud.guild_system != null and hud.guild_system.has_method("reset_for_new_game"):
		hud.guild_system.reset_for_new_game()
	if hud.world != null:
		hud.world.discovered_regions.clear()
	if hud.command_system != null:
		hud.command_system.duel_wins = 0
	hud._banner_queue.clear()
	if hud.core_loop != null:
		hud.core_loop.start()
	if hud._sync_settings_ui.is_valid():
		hud._sync_settings_ui.call()
	hud.push_log("Entered world as %s (%s · %s). [C] Stats · [I] Workshop · [K] Skills · [J] Journal · [T] Chat · [F1] Controls." % [chosen_name, race_data["name"], job_label])
	if hud.dialogue_system != null and hud.story_system != null and not hud.story_system.seen_cutscenes.has("prologue"):
		hud.story_system.seen_cutscenes["prologue"] = true
		hud.dialogue_system.play_cutscene("prologue")


static func _get_selected_job_id(hud: HUDController) -> String:
	if hud.start_job_opt != null and hud.start_job_opt.item_count > 0:
		var idx: int = clampi(hud.start_job_opt.selected, 0, hud.start_job_opt.item_count - 1)
		var meta_id: String = String(hud.start_job_opt.get_item_metadata(idx))
		if not meta_id.is_empty():
			return meta_id
	if hud.world_creation_panel != null:
		return hud.world_creation_panel.get_selected_job_id()
	return "blacksmith"


static func _sync_creator_job_from_id(hud: HUDController, job_id: String) -> void:
	if hud.start_job_opt == null:
		return
	var target: String = job_id.strip_edges().to_lower()
	for i in range(hud.start_job_opt.item_count):
		if String(hud.start_job_opt.get_item_metadata(i)).to_lower() == target:
			hud.start_job_opt.select(i)
			sync_world_hero_summary(hud)
			return


static func _enter_gameplay(hud: HUDController) -> void:
	if hud.start_panel != null:
		hud.start_panel.visible = false
	sync_start_panel_backdrop(hud)
	if hud.world_creation_panel != null:
		hud.world_creation_panel.visible = false
	hud.game_started = true
	hud._minimap_dirty = true
	var want_creative: bool = String(hud._active_world_config.get("game_mode", "")).to_lower() == "creative"
	if not hud._active_world_config.is_empty():
		if hud.player != null:
			hud.player.set_creative_mode(want_creative)
		if hud.settings_system != null:
			hud.settings_system.creative_mode = want_creative
	hud._gameplay_builder.on_enter_world(hud)
	hud._sync_gameplay_hud_visibility()
	if hud.combat != null:
		hud.combat.survival_active = not want_creative
	if hud.player != null:
		hud.player.set_preview_mode(false)
		hud.player.set_ui_blocking(false)
	hud._refresh_minimap_texture()


static func start_new_world_flow(hud: HUDController, config: Dictionary) -> void:
	hud._active_world_config = config.duplicate()
	if hud.start_seed_edit != null:
		hud.start_seed_edit.text = String(config.get("seed_text", str(WorldManager.DEFAULT_WORLD_SEED)))
	if hud.world_creation_panel != null:
		hud.world_creation_panel.visible = false
	if hud.start_panel != null:
		hud.start_panel.visible = false
	sync_start_panel_backdrop(hud)

	var is_headless: bool = DisplayServer.get_name() == "headless"
	var reduced: bool = hud.settings_system != null and hud.settings_system.reduced_motion
	if hud.loading_screen_overlay == null:
		confirm_starter(hud)
		return
	hud.loading_screen_overlay.begin_loading(
		config,
		func(): _apply_world_config_before_enter(hud, config),
		func():
			confirm_starter(hud)
			var wname: String = String(config.get("world_name", "Dawnlight Reach"))
			var plabel: String = String(config.get("preset_label", "Balanced Taros Realm"))
			var gmode: String = String(config.get("game_mode", "Survival"))
			hud.push_log("World '%s' ready (%s · %s)." % [wname, plabel, gmode]),
		reduced,
		is_headless
	)


static func _apply_world_config_before_enter(hud: HUDController, config: Dictionary) -> void:
	if hud.world == null:
		return
	var seed_val: int = int(config.get("seed_value", WorldManager.DEFAULT_WORLD_SEED))
	var preset_id: String = String(config.get("preset_id", "default"))
	if seed_val != hud.world.world_seed:
		hud.world.set_world_seed(seed_val, preset_id if not preset_id.is_empty() else "default")
		hud._minimap_dirty = true


static func _launch_saved_world_with_loading(hud: HUDController, slot_name: String) -> void:
	var is_headless: bool = DisplayServer.get_name() == "headless"
	var reduced: bool = hud.settings_system != null and hud.settings_system.reduced_motion
	var cfg := {
		"world_name": "Saved Realm (%s)" % slot_name.capitalize(),
		"preset_label": "Saved World",
		"game_mode": "Resume",
		"seed_text": hud.start_seed_edit.text.strip_edges() if hud.start_seed_edit != null else str(WorldManager.DEFAULT_WORLD_SEED),
	}
	if hud.world_creation_panel != null:
		hud.world_creation_panel.visible = false
	if hud.start_panel != null:
		hud.start_panel.visible = false
	sync_start_panel_backdrop(hud)
	if hud.loading_screen_overlay == null:
		if hud.save_manager != null and hud.save_manager.load_game(slot_name):
			_enter_gameplay(hud)
		return
	hud.loading_screen_overlay.begin_loading(
		cfg,
		func():
			if hud.player != null and hud.player.appearance_state.is_empty():
				apply_live_preview(hud)
			if hud.save_manager != null:
				hud.save_manager.load_game(slot_name),
		func():
			_enter_gameplay(hud)
			if hud.core_loop != null:
				hud.core_loop.resume()
			if hud._sync_settings_ui.is_valid():
				hud._sync_settings_ui.call(),
		reduced,
		is_headless
	)


static func populate_character_variants(hud: HUDController) -> void:
	if hud._creator_variant_opt == null:
		return
	hud._creator_variant_opt.clear()
	var variants: Array = []
	if ClassDB.class_exists("HumanoidRig") or (hud.player != null and hud.player.has_method("get_main_character_variants")):
		if hud.player != null and hud.player.has_method("get_main_character_variants"):
			variants = hud.player.call("get_main_character_variants") as Array
	if variants.is_empty():
		var rig_script: GDScript = load("res://scripts/entities/humanoid_rig.gd") as GDScript
		if rig_script != null and rig_script.has_method("get_main_character_variants"):
			variants = rig_script.call("get_main_character_variants") as Array
	if variants.is_empty():
		hud._creator_variant_opt.add_item("Standard Hero Rig")
		hud._creator_variant_opt.set_item_metadata(0, "")
		return
	for i in range(variants.size()):
		var v: Dictionary = variants[i] as Dictionary
		var lbl: String = String(v.get("label", v.get("key", "Variant %d" % (i + 1))))
		hud._creator_variant_opt.add_item(lbl)
		hud._creator_variant_opt.set_item_metadata(i, String(v.get("key", "")))


static func _on_creator_variant_selected(hud: HUDController) -> void:
	if hud._creator_variant_opt == null or hud.player == null:
		return
	var idx: int = hud._creator_variant_opt.selected
	if idx < 0:
		return
	var vkey: String = String(hud._creator_variant_opt.get_item_metadata(idx))
	if not vkey.is_empty() and hud.player.has_method("set_character_variant"):
		hud.player.call("set_character_variant", vkey)
		sync_body_type_pills(hud)
	sync_world_hero_summary(hud)


static func cycle_character_variant(hud: HUDController) -> void:
	populate_character_variants(hud)
	if hud._creator_variant_opt == null or hud._creator_variant_opt.item_count <= 0:
		return
	var next_idx: int = (hud._creator_variant_opt.selected + 1) % hud._creator_variant_opt.item_count
	hud._creator_variant_opt.select(next_idx)
	_on_creator_variant_selected(hud)


static func randomize_character_look(hud: HUDController) -> void:
	if hud.player != null and hud.player.has_method("randomize_character_appearance"):
		hud.player.call("randomize_character_appearance", "")
		sync_body_type_pills(hud)
	else:
		if hud.start_face_opt != null and hud.start_face_opt.item_count > 0:
			hud.start_face_opt.select(randi() % hud.start_face_opt.item_count)
		if hud.start_eye_opt != null and hud.start_eye_opt.item_count > 0:
			hud.start_eye_opt.select(randi() % hud.start_eye_opt.item_count)
		if hud.start_skin_opt != null and hud.start_skin_opt.item_count > 0:
			hud.start_skin_opt.select(randi() % hud.start_skin_opt.item_count)
		if hud.start_hair_style_opt != null and hud.start_hair_style_opt.item_count > 0:
			hud.start_hair_style_opt.select(randi() % hud.start_hair_style_opt.item_count)
		if hud.start_hair_opt != null and hud.start_hair_opt.item_count > 0:
			hud.start_hair_opt.select(randi() % hud.start_hair_opt.item_count)
		if hud.start_palette_opt != null and hud.start_palette_opt.item_count > 0:
			hud.start_palette_opt.select(randi() % hud.start_palette_opt.item_count)
		apply_live_preview(hud)
	sync_world_hero_summary(hud)


static func sync_world_hero_summary(hud: HUDController) -> void:
	if hud.world_creation_panel == null:
		return
	var hname: String = hud.start_name_edit.text.strip_edges() if hud.start_name_edit != null else "Traveler"
	var btype: String = hud.player.body_type if hud.player != null else "male"
	var cult: String = hud.start_culture_opt.get_item_text(hud.start_culture_opt.selected) if hud.start_culture_opt != null and hud.start_culture_opt.selected >= 0 else "Yoruba"
	var rname: String = hud.start_race_opt.get_item_text(hud.start_race_opt.selected) if hud.start_race_opt != null and hud.start_race_opt.selected >= 0 else "Human"
	var job: String = hud.start_job_opt.get_item_text(hud.start_job_opt.selected) if hud.start_job_opt != null and hud.start_job_opt.selected >= 0 else "Adventurer"
	var vlabel: String = "Standard Hero Rig"
	if hud._creator_variant_opt != null and hud._creator_variant_opt.item_count > 0 and hud._creator_variant_opt.selected >= 0:
		vlabel = hud._creator_variant_opt.get_item_text(hud._creator_variant_opt.selected)
	hud.world_creation_panel.update_hero_summary(hname, btype, cult, rname, job, vlabel)


static func return_to_title(hud: HUDController) -> void:
	if hud.save_manager != null and hud.game_started:
		hud.save_manager.save_game("auto", true)
	if hud.crossplay != null and hud.crossplay.network_mode != "OFFLINE_SOLO":
		hud.crossplay.disconnect_session()
	if hud.world != null:
		hud.world.is_paused = false
	hud._paused_by_esc_menu = false
	hud._opened_settings_from_title = false
	hud.game_started = false
	if hud.has_method("close_chat_log_input"):
		hud.call("close_chat_log_input")
	if hud.world_creation_panel != null:
		hud.world_creation_panel.visible = false
	if hud.loading_screen_overlay != null:
		hud.loading_screen_overlay.visible = false
	var cre_p: Control = hud.get("creative_inventory_panel") as Control
	if cre_p != null:
		cre_p.visible = false
	for p in [hud.stats_panel, hud.system_stat_sheet_panel, hud.forge_panel, hud.cauldron_panel, hud.merchant_panel, hud.map_panel, hud.journal_panel, hud.settings_panel, hud.command_panel, hud.skill_tree_panel, hud.crafting_shelter_panel, hud.villager_trade_panel, hud.creature_finder_panel, hud.guild_bounty_panel]:
		if p != null:
			p.visible = false
	if hud.esc_menu_backdrop != null:
		hud.esc_menu_backdrop.visible = false
	if hud.subtitle_panel != null:
		hud.subtitle_panel.visible = false
	if hud.combat != null:
		hud.combat.survival_active = false
	if hud.player != null:
		if not hud.player.active_vehicle.is_empty():
			hud.player.exit_active_vehicle()
		if hud.player.active_mount != null and is_instance_valid(hud.player.active_mount):
			hud.player.exit_active_mount()
		hud.player.set_preview_mode(true)
		hud.player.set_ui_blocking(true)
	if hud.core_loop != null:
		hud.core_loop.set_game_active(false)
	hud._sync_gameplay_hud_visibility()
	if hud.start_panel != null:
		hud.start_panel.visible = true
		show_view(hud, "title")
	refresh_title_state(hud)
	if hud._sync_settings_ui.is_valid():
		hud._sync_settings_ui.call()
	hud._reset_footer_confirms()
	hud.push_log("Returned to Title Screen (World auto-saved).")
