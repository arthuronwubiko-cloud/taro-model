class_name Item3DViewportCard
extends Control

signal asset_selected(asset_id: String)

const UITheme := preload("res://scripts/ui/taros_ui_theme.gd")

const VIEWPORT_SIZE := Vector2i(256, 256)
const SPIN_SPEED := 0.8
const SNAPSHOT_CACHE_CAP: int = 64

static var _viewport_pool: Array[SubViewport] = []
static var _snapshot_cache: Dictionary = {}
static var _snapshot_cache_order: Array[String] = []
static var _bake_queue: Array[Item3DViewportCard] = []
static var _bake_inflight: Item3DViewportCard = null
static var _bake_expected_id: String = ""
static var _pump_scheduled: bool = false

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
	viewport_container.visible = false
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
	visibility_changed.connect(_on_visibility_changed)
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
	_release_asset(false)
	asset_id = id
	if force_refresh and not id.is_empty():
		_snapshot_cache.erase(id)
		var ord_idx: int = _snapshot_cache_order.find(id)
		if ord_idx != -1:
			_snapshot_cache_order.remove_at(ord_idx)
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
	if _snapshot_cache.has(id) and not force_refresh and not selected and not hovered:
		_apply_cached_snapshot(_snapshot_cache[id] as Texture2D)
	elif selected or hovered:
		viewport_container.visible = true
		snapshot_rect.visible = false
		viewport.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	else:
		viewport_container.visible = false
		snapshot_rect.visible = false
		viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
		_enqueue_bake()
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
		viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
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
	light.shadow_enabled = false
	light.light_bake_mode = Light3D.BAKE_DISABLED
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
	var cam_pos := center + Vector3(0.0, max_extent * 0.08, distance)
	if camera.is_inside_tree():
		camera.position = cam_pos
		camera.look_at(center, Vector3.UP)
	else:
		camera.look_at_from_position(cam_pos, center, Vector3.UP)

func _process(delta: float) -> void:
	if model_root == null or not is_visible_in_tree():
		return
	if spin_enabled and (selected or hovered) and not _orbit_dragging:
		model_root.rotation.y += SPIN_SPEED * delta
		if viewport != null and viewport.render_target_update_mode != SubViewport.UPDATE_WHEN_VISIBLE:
			viewport.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE

func _apply_cached_snapshot(tex: Texture2D) -> void:
	snapshot_rect.texture = tex
	snapshot_rect.visible = tex != null
	viewport_container.visible = false
	if viewport != null:
		viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED

func _sync_render_mode() -> void:
	if viewport == null:
		return
	if selected or hovered:
		_cancel_pending_bake()
		viewport_container.visible = true
		snapshot_rect.visible = false
		viewport.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	else:
		if _snapshot_cache.has(asset_id):
			_apply_cached_snapshot(_snapshot_cache[asset_id] as Texture2D)
		else:
			viewport_container.visible = false
			snapshot_rect.visible = false
			viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
			_enqueue_bake()

func _on_visibility_changed() -> void:
	if is_visible_in_tree() and model_root != null and not asset_id.is_empty():
		if not selected and not hovered and not _snapshot_cache.has(asset_id):
			_enqueue_bake()

func _enqueue_bake() -> void:
	if asset_id.is_empty() or viewport == null or model_root == null:
		return
	if selected or hovered:
		return
	if _bake_inflight == self and _bake_expected_id == asset_id:
		return
	if not _bake_queue.has(self):
		_bake_queue.append(self)
	_schedule_pump()

func _cancel_pending_bake() -> void:
	var idx: int = _bake_queue.find(self)
	if idx != -1:
		_bake_queue.remove_at(idx)
	if _bake_inflight == self:
		_bake_inflight = null
		_bake_expected_id = ""
		if RenderingServer.frame_post_draw.is_connected(_on_bake_frame_post_draw):
			RenderingServer.frame_post_draw.disconnect(_on_bake_frame_post_draw)
		if not _bake_queue.is_empty():
			_schedule_pump()

static func _schedule_pump() -> void:
	if _pump_scheduled or _bake_inflight != null or _bake_queue.is_empty():
		return
	_pump_scheduled = true
	_pump_bake_queue.call_deferred()

static func _pump_bake_queue() -> void:
	_pump_scheduled = false
	if _bake_inflight != null:
		return
	while not _bake_queue.is_empty():
		var card: Item3DViewportCard = _bake_queue[0]
		_bake_queue.remove_at(0)
		if not is_instance_valid(card) or card.viewport == null or card.asset_id.is_empty():
			continue
		if card.selected or card.hovered:
			continue
		if _snapshot_cache.has(card.asset_id):
			card._apply_cached_snapshot(_snapshot_cache[card.asset_id] as Texture2D)
			continue
		if not card.is_inside_tree() or not card.is_visible_in_tree():
			continue
		_bake_inflight = card
		_bake_expected_id = card.asset_id
		card.snapshot_rect.visible = false
		card.viewport_container.visible = true
		card.viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
		if not RenderingServer.frame_post_draw.is_connected(_on_bake_frame_post_draw):
			RenderingServer.frame_post_draw.connect(_on_bake_frame_post_draw, CONNECT_ONE_SHOT)
		if DisplayServer.get_name() == "headless":
			_on_headless_bake_guard.call_deferred(card, card.asset_id)
		return

static func _on_headless_bake_guard(expected_card: Item3DViewportCard, expected_id: String) -> void:
	if _bake_inflight != expected_card or _bake_expected_id != expected_id:
		return
	if RenderingServer.frame_post_draw.is_connected(_on_bake_frame_post_draw):
		RenderingServer.frame_post_draw.disconnect(_on_bake_frame_post_draw)
	_on_bake_frame_post_draw()

static func _on_bake_frame_post_draw() -> void:
	var card: Item3DViewportCard = _bake_inflight
	var expected_id: String = _bake_expected_id
	_bake_inflight = null
	_bake_expected_id = ""
	if is_instance_valid(card) and card.asset_id == expected_id and card.viewport != null and card.is_inside_tree():
		var img: Image = null
		if DisplayServer.get_name() != "headless":
			var vp_tex: Texture2D = card.viewport.get_texture()
			if vp_tex != null:
				img = vp_tex.get_image()
		if img != null and not img.is_empty():
			var img_tex: ImageTexture = ImageTexture.create_from_image(img)
			if img_tex != null:
				_store_snapshot(expected_id, img_tex)
				card.snapshot_rect.texture = img_tex
				if not card.selected and not card.hovered:
					card.snapshot_rect.visible = true
					card.viewport_container.visible = false
					card.viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
		else:
			if not card.selected and not card.hovered:
				card.viewport_container.visible = false
				card.viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	if not _bake_queue.is_empty():
		_schedule_pump()

static func _store_snapshot(id: String, img_tex: ImageTexture) -> void:
	_snapshot_cache[id] = img_tex
	var existing_idx: int = _snapshot_cache_order.find(id)
	if existing_idx != -1:
		_snapshot_cache_order.remove_at(existing_idx)
	_snapshot_cache_order.append(id)
	while _snapshot_cache_order.size() > SNAPSHOT_CACHE_CAP:
		var evict_id: String = _snapshot_cache_order[0]
		_snapshot_cache_order.remove_at(0)
		_snapshot_cache.erase(evict_id)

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
				viewport.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
			accept_event()
	elif event is InputEventKey:
		var kev: InputEventKey = event as InputEventKey
		if kev.pressed and not kev.echo and kev.keycode in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]:
			set_selected(true)
			asset_selected.emit(asset_id)
			accept_event()

static func _clear_meshes_recursive(n: Node) -> void:
	if n is MeshInstance3D:
		(n as MeshInstance3D).mesh = null
	for c in n.get_children():
		_clear_meshes_recursive(c)

func _release_asset(immediate_free: bool = false) -> void:
	_cancel_pending_bake()
	if model_root != null:
		if model_root.get_parent() != null:
			model_root.get_parent().remove_child(model_root)
		if immediate_free:
			_clear_meshes_recursive(model_root)
			model_root.free()
		else:
			if DisplayServer.get_name() == "headless":
				_clear_meshes_recursive(model_root)
			model_root.queue_free()
		model_root = null
	if studio_root != null:
		if studio_root.get_parent() != null:
			studio_root.get_parent().remove_child(studio_root)
		if immediate_free:
			studio_root.free()
		else:
			studio_root.queue_free()
		studio_root = null
	if viewport != null:
		viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
		if viewport.get_parent() == viewport_container:
			viewport_container.remove_child(viewport)
		if immediate_free:
			_clear_meshes_recursive(viewport)
			for child in viewport.get_children():
				viewport.remove_child(child)
				child.free()
			viewport.world_3d = null
			viewport.free()
		else:
			_viewport_pool.append(viewport)
		viewport = null
	camera = null
	if is_instance_valid(snapshot_rect):
		snapshot_rect.texture = null
		snapshot_rect.visible = false
	if is_instance_valid(viewport_container):
		viewport_container.visible = false

func _notification(what: int) -> void:
	if what == NOTIFICATION_EXIT_TREE:
		_cancel_pending_bake()
		if is_instance_valid(viewport):
			viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	elif what == NOTIFICATION_PREDELETE:
		_release_asset(true)
	elif what == NOTIFICATION_ENTER_TREE:
		if model_root != null and not asset_id.is_empty() and not selected and not hovered and not _snapshot_cache.has(asset_id):
			_enqueue_bake()

static func clear_cache() -> void:
	_snapshot_cache.clear()
	_snapshot_cache_order.clear()

static func clear_viewport_pool() -> void:
	if RenderingServer.frame_post_draw.is_connected(_on_bake_frame_post_draw):
		RenderingServer.frame_post_draw.disconnect(_on_bake_frame_post_draw)
	for vp in _viewport_pool:
		if is_instance_valid(vp):
			vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
			NodeUtils.clear_meshes_recursive(vp)
			for child in vp.get_children():
				vp.remove_child(child)
				child.free()
			vp.world_3d = null
			if vp.get_parent() != null:
				vp.get_parent().remove_child(vp)
			vp.free()
	_viewport_pool.clear()
	_bake_queue.clear()
	_bake_inflight = null
	_bake_expected_id = ""
	_pump_scheduled = false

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