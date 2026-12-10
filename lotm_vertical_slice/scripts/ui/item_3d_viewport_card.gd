class_name Item3DViewportCard
extends Control

signal asset_selected(asset_id: String)

const VIEWPORT_SIZE := Vector2i(256, 256)
const SPIN_SPEED := 0.8

static var _viewport_pool: Array[SubViewport] = []
static var _snapshot_cache: Dictionary = {}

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
var optimizer: LowSpecMemoryAndHDDOptimizer

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	custom_minimum_size = Vector2(256.0, 256.0)
	viewport_container = SubViewportContainer.new()
	viewport_container.set_anchors_preset(Control.PRESET_FULL_RECT)
	viewport_container.stretch = true
	add_child(viewport_container)
	snapshot_rect = TextureRect.new()
	snapshot_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	snapshot_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	snapshot_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	snapshot_rect.visible = false
	add_child(snapshot_rect)
	mouse_entered.connect(func(): hovered = true)
	mouse_exited.connect(func(): hovered = false)
	gui_input.connect(_on_gui_input)

func set_optimizer(value: LowSpecMemoryAndHDDOptimizer) -> void:
	optimizer = value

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

func set_selected(value: bool) -> void:
	selected = value
	_sync_render_mode()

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
	_add_light("KeyLight", Vector3(3.2, 4.2, 4.0), Color(1.0, 0.82, 0.58), 2.4)
	_add_light("RimLight", Vector3(-3.5, 2.8, 1.2), Color(0.28, 0.58, 1.0), 2.1)
	_add_light("FillLight", Vector3(1.8, -1.2, 3.2), Color(0.78, 0.92, 1.0), 1.35)
	var world_environment := WorldEnvironment.new()
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color(0.0, 0.0, 0.0, 0.0)
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color(0.38, 0.42, 0.48)
	environment.ambient_light_energy = 0.45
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
	if spin_enabled and (selected or hovered):
		model_root.rotation.y += SPIN_SPEED * delta
		viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	elif viewport.render_target_update_mode != SubViewport.UPDATE_DISABLED:
		_cache_snapshot()
		_sync_render_mode()

func _cache_snapshot() -> void:
	if asset_id.is_empty() or viewport == null:
		return
	var texture := viewport.get_texture()
	if texture == null:
		return
	_snapshot_cache[asset_id] = texture
	snapshot_rect.texture = texture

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
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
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

static func _has_discrete_gpu() -> bool:
	return RenderingServer.get_video_adapter_type() == RenderingDevice.DEVICE_TYPE_DISCRETE_GPU