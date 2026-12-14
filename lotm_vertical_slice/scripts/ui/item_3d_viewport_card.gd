class_name Item3DViewportCard
extends Control

signal asset_selected(asset_id: String)

const UITheme := preload("res://scripts/ui/taros_ui_theme.gd")

const VIEWPORT_SIZE := Vector2i(256, 256)
const SPIN_SPEED := 0.8
const SNAPSHOT_CACHE_CAP: int = 32

static var _viewport_pool: Array[SubViewport] = []
static var _snapshot_cache: Dictionary = {}
static var _snapshot_cache_order: Array[String] = []

var asset_id: String = ""
var asset_spec: Dictionary = {}
var viewport: SubViewport
var viewport_container: SubViewportContainer
var snapshot_rect: TextureRect
var model_root: Node3D
var camera: Camera3D
var studio_root: Node3D
var selected: bool = false
var hovered: bool = false
var spin_enabled: bool = true
var high_contrast: bool = false
var optimizer: LowSpecMemoryAndHDDOptimizer
var _frame_overlay: _CardFrameOverlay
var _orbit_dragging: bool = false

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	focus_mode = Control.FOCUS_ALL
	custom_minimum_size = Vector2(256.0, 256.0)
	viewport_container = SubViewportContainer.new()
	viewport_container.set_anchors_preset(Control.PRESET_FULL_RECT)
	viewport_container.stretch = true
	viewport_container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(viewport_container)
	snapshot_rect = TextureRect.new()
	snapshot_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	snapshot_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	snapshot_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	snapshot_rect.visible = false
	snapshot_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(snapshot_rect)
	_frame_overlay = _CardFrameOverlay.new()
	_frame_overlay.owner_card = self
	add_child(_frame_overlay)
	mouse_entered.connect(func():
		hovered = true
		_sync_render_mode()
		_redraw_frame()
	)
	mouse_exited.connect(func():
		hovered = false
		_orbit_dragging = false
		_sync_render_mode()
		_redraw_frame()
	)
	focus_entered.connect(_redraw_frame)
	focus_exited.connect(_redraw_frame)
	gui_input.connect(_on_gui_input)

func _redraw_frame() -> void:
	queue_redraw()
	if _frame_overlay != null:
		_frame_overlay.queue_redraw()

func _draw() -> void:
	var rect := Rect2(Vector2.ZERO, size)
	draw_rect(rect, UITheme.COLOR_OBSIDIAN, true)
	var center: Vector2 = size * 0.5
	var glow_r: float = minf(size.x, size.y) * 0.42
	if glow_r > 4.0:
		var glow_col: Color = Color(0.620, 0.400, 0.980, 0.14) if selected else (Color(0.784, 0.608, 0.235, 0.12) if hovered else Color(0.106, 0.122, 0.165, 0.72))
		draw_circle(center, glow_r, glow_col)

func set_optimizer(value: LowSpecMemoryAndHDDOptimizer) -> void:
	optimizer = value

func set_high_contrast(enabled: bool) -> void:
	high_contrast = enabled
	_redraw_frame()

func set_asset(id: String, force_refresh: bool = false) -> void:
	if id == asset_id and not force_refresh:
		return
	_release_asset()
	asset_id = id
	asset_spec = Asset3DSpecRegistry.get_asset(id)
	if asset_spec.is_empty():
		push_error("Item3DViewportCard: unknown asset %s" % id)
		return
	_acquire_viewport()
	_build_studio()
	model_root = Model3DLoader.load_asset(id, optimizer)
	if model_root == null:
		return
	viewport.add_child(model_root)
	_frame_model()
	if _snapshot_cache.has(id) and not selected and not hovered:
		snapshot_rect.texture = _snapshot_cache[id]
		snapshot_rect.visible = true
		viewport_container.visible = false
	else:
		viewport_container.visible = true
		snapshot_rect.visible = false
		viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_redraw_frame()

func set_selected(value: bool) -> void:
	selected = value
	_sync_render_mode()
	_redraw_frame()

func set_spin_enabled(value: bool) -> void:
	spin_enabled = value

func _acquire_viewport() -> void:
	if viewport == null:
		if _viewport_pool.is_empty():
			viewport = SubViewport.new()
		else:
			viewport = _viewport_pool.pop_back()
		viewport.name = "Item3DViewport"
		viewport.size = VIEWPORT_SIZE
		viewport.transparent_bg = true
		viewport.own_world_3d = true
		viewport.msaa_3d = Viewport.MSAA_2X if _has_discrete_gpu() else Viewport.MSAA_DISABLED
		viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		viewport_container.add_child(viewport)

func _build_studio() -> void:
	studio_root = Node3D.new()
	studio_root.name = "StudioRig"
	viewport.add_child(studio_root)
	camera = Camera3D.new()
	camera.current = true
	camera.fov = 40.0
	camera.position = Vector3(0.0, 0.0, 4.0)
	studio_root.add_child(camera)
	# Victorian-occult 3-point chiaroscuro studio rig:
	# Warm brass key (#FFD294), cool occult violet-blue rim (#8C68FA), balanced stone fill (#A8B6CE)
	_add_light("KeyLight", Vector3(3.2, 4.2, 4.0), Color("#FFD294"), 2.65)
	_add_light("RimLight", Vector3(-3.5, 2.8, -1.5), Color("#8C68FA"), 2.35)
	_add_light("FillLight", Vector3(1.8, -1.2, 3.2), Color("#A8B6CE"), 1.15)
	var world_environment := WorldEnvironment.new()
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color(0.0, 0.0, 0.0, 0.0)
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color(0.28, 0.31, 0.38)
	environment.ambient_light_energy = 0.36
	environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	world_environment.environment = environment
	studio_root.add_child(world_environment)

func _add_light(light_name: String, position: Vector3, color: Color, energy: float) -> void:
	var light := OmniLight3D.new()
	light.name = light_name
	light.position = position
	light.light_color = color
	light.light_energy = energy
	light.omni_range = 12.0
	studio_root.add_child(light)

func _frame_model() -> void:
	if model_root == null or camera == null:
		return
	var bounds := Model3DLoader.get_model_aabb(model_root)
	var size := bounds.size
	var max_extent := maxf(maxf(size.x, size.y), size.z)
	if max_extent <= 0.001:
		max_extent = 1.0
	var center := bounds.get_center()
	var distance := max_extent / (2.0 * tan(deg_to_rad(camera.fov * 0.5))) * 1.42
	camera.position = center + Vector3(0.0, max_extent * 0.08, distance)
	camera.look_at(center, Vector3.UP)

func _process(delta: float) -> void:
	if model_root == null or not is_visible_in_tree():
		return
	if spin_enabled and (selected or hovered) and not _orbit_dragging:
		model_root.rotation.y += SPIN_SPEED * delta
		viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	elif viewport.render_target_update_mode != SubViewport.UPDATE_DISABLED and not _orbit_dragging:
		_cache_snapshot()
		_sync_render_mode()

func _cache_snapshot() -> void:
	if asset_id.is_empty() or viewport == null:
		return
	var vp_tex: Texture2D = viewport.get_texture()
	if vp_tex == null:
		return
	var img: Image = vp_tex.get_image()
	if img == null or img.is_empty():
		return
	var img_tex: ImageTexture = ImageTexture.create_from_image(img)
	if img_tex == null:
		return
	_snapshot_cache[asset_id] = img_tex
	var existing_idx: int = _snapshot_cache_order.find(asset_id)
	if existing_idx != -1:
		_snapshot_cache_order.remove_at(existing_idx)
	_snapshot_cache_order.append(asset_id)
	while _snapshot_cache_order.size() > SNAPSHOT_CACHE_CAP:
		var evict_id: String = _snapshot_cache_order[0]
		_snapshot_cache_order.remove_at(0)
		_snapshot_cache.erase(evict_id)
	snapshot_rect.texture = img_tex

func _sync_render_mode() -> void:
	if viewport == null:
		return
	if selected or hovered:
		viewport_container.visible = true
		snapshot_rect.visible = false
		viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	else:
		_cache_snapshot()
		viewport_container.visible = false
		snapshot_rect.visible = true
		viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED

func _on_gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				_orbit_dragging = true
				grab_focus()
				set_selected(true)
				asset_selected.emit(asset_id)
			else:
				_orbit_dragging = false
			accept_event()
	elif event is InputEventMouseMotion:
		var mm: InputEventMouseMotion = event as InputEventMouseMotion
		if _orbit_dragging and model_root != null:
			model_root.rotation.y += mm.relative.x * 0.012
			if viewport != null:
				viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
			accept_event()
	elif event is InputEventKey:
		var kev: InputEventKey = event as InputEventKey
		if kev.pressed and not kev.echo and kev.keycode in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]:
			set_selected(true)
			asset_selected.emit(asset_id)
			accept_event()

func _release_asset() -> void:
	if model_root != null:
		model_root.queue_free()
		model_root = null
	if studio_root != null:
		studio_root.queue_free()
		studio_root = null
	if viewport != null:
		viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
		viewport_container.remove_child(viewport)
		_viewport_pool.append(viewport)
		viewport = null
	camera = null
	snapshot_rect.texture = null
	snapshot_rect.visible = false
	viewport_container.visible = true

func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		_release_asset()

static func clear_cache() -> void:
	_snapshot_cache.clear()
	_snapshot_cache_order.clear()

static func _has_discrete_gpu() -> bool:
	return RenderingServer.get_video_adapter_type() == RenderingDevice.DEVICE_TYPE_DISCRETE_GPU


class _CardFrameOverlay extends Control:
	var owner_card: Control

	func _init() -> void:
		set_anchors_preset(Control.PRESET_FULL_RECT)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		if owner_card == null:
			return
		var rect := Rect2(Vector2.ZERO, size)
		var is_sel: bool = bool(owner_card.get("selected"))
		var is_hov: bool = bool(owner_card.get("hovered"))
		var is_hc: bool = bool(owner_card.get("high_contrast"))
		var has_foc: bool = owner_card.has_focus()

		var border_col: Color = UITheme.COLOR_BRASS_BRIGHT if (is_sel or is_hov or is_hc) else Color(UITheme.COLOR_BRASS.r, UITheme.COLOR_BRASS.g, UITheme.COLOR_BRASS.b, 0.72)
		var bw: float = 2.0 if (is_sel or is_hov or is_hc) else 1.0
		draw_rect(rect.grow(-0.5), border_col, false, bw)

		if is_sel:
			draw_rect(rect.grow(-3.0), UITheme.COLOR_VIOLET, false, 1.5)

		# Crisp Victorian brass corner brackets (perimeter only — zero viewport obstruction)
		var arm: float = 10.0
		var b_col: Color = UITheme.COLOR_BRASS_BRIGHT if (is_sel or is_hov) else UITheme.COLOR_BRASS
		var corners: Array[Array] = [
			[Vector2(2.0, 2.0), Vector2(1.0, 0.0), Vector2(0.0, 1.0)],
			[Vector2(size.x - 2.0, 2.0), Vector2(-1.0, 0.0), Vector2(0.0, 1.0)],
			[Vector2(2.0, size.y - 2.0), Vector2(1.0, 0.0), Vector2(0.0, -1.0)],
			[Vector2(size.x - 2.0, size.y - 2.0), Vector2(-1.0, 0.0), Vector2(0.0, -1.0)]
		]
		for c_arr: Array in corners:
			var pt: Vector2 = c_arr[0] as Vector2
			var dx: Vector2 = c_arr[1] as Vector2
			var dy: Vector2 = c_arr[2] as Vector2
			draw_line(pt, pt + dx * arm, b_col, 2.0, true)
			draw_line(pt, pt + dy * arm, b_col, 2.0, true)

		if has_foc:
			draw_rect(rect.grow(-1.0), UITheme.COLOR_PARCHMENT, false, float(UITheme.FOCUS_RING_WIDTH))