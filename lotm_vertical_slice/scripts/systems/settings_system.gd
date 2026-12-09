class_name SettingsSystem
extends Node

## Roblox + Minecraft Style Settings System:
## - Controls: Mouse Sensitivity, Controller Sensitivity, Invert Y, Camera FOV, Voice TTS
## - Video / Chunk / FX: Render Distance, Chunk Loading Radius (1..4), Particles Mode,
##   Special Effects Mode (Effect Mode / Balanced / Low Spark / Off), Power Mode (Low Power Mode), Shadows
## - Gameplay: Minecraft-style Creative Mode toggle
## - Persists to user://taros_settings.cfg

signal settings_changed

const SETTINGS_PATH := "user://taros_settings.cfg"

const PARTICLES_MODES: Array[String] = ["All", "Decreased", "Minimal", "Off"]
const EFFECTS_MODES: Array[String] = ["High (Effect Mode)", "Balanced", "Low Spark", "Off"]
const POWER_MODES: Array[String] = ["High Fidelity", "Balanced", "Low Power Mode"]
const SHADOWS_MODES: Array[String] = ["High", "Low", "Off"]
const CAMERA_VIEWS: Array[String] = ["First-Person", "Third-Person Back", "Third-Person Front"]

# Roblox-style Control & Camera Settings
var mouse_sensitivity: float = 1.0          # Multiplier 0.1 .. 3.0
var controller_sensitivity: float = 1.0     # Multiplier 0.5 .. 4.0
var invert_y: bool = false
var camera_fov: float = 75.0                # 60 .. 110 degrees
var camera_view: int = 1                    # 0=First-Person, 1=Third-Person Back, 2=Third-Person Front
var tts_voices_enabled: bool = true

# Minecraft-style Graphics, Chunks, Particles & Power Settings
var render_distance: float = 900.0          # 150 .. 1200 meters
var chunk_load_radius: int = 2              # 1 (3x3), 2 (5x5), 3 (7x7), 4 (9x9)
var particles_mode: String = "All"
var effects_mode: String = "High (Effect Mode)"
var power_mode: String = "Balanced"
var shadows_mode: String = "High"

# Minecraft-style Creative Mode
var creative_mode: bool = false
var _save_dirty: bool = false
var _save_debounce_timer: float = 0.0

func _ready() -> void:
	load_settings()

func _process(delta: float) -> void:
	if _save_dirty:
		_save_debounce_timer -= delta
		if _save_debounce_timer <= 0.0:
			save_settings()

func _exit_tree() -> void:
	if _save_dirty:
		save_settings()

func should_spawn_vfx(is_major_effect: bool = false) -> bool:
	if particles_mode == "Off" or effects_mode == "Off":
		return false
	if particles_mode == "Minimal" and not is_major_effect:
		return false
	if particles_mode == "Decreased" and not is_major_effect and randf() > 0.5:
		return false
	return true

func get_vfx_scale_multiplier() -> float:
	match effects_mode:
		"High (Effect Mode)":
			return 1.25
		"Balanced":
			return 1.0
		"Low Spark":
			return 0.55
		_:
			return 0.0

func get_vfx_emission_multiplier() -> float:
	match effects_mode:
		"High (Effect Mode)":
			return 2.8
		"Balanced":
			return 2.0
		"Low Spark":
			return 0.75
		_:
			return 0.0

func apply_preset(preset_name: String) -> String:
	var p := preset_name.to_lower().strip_edges()
	match p:
		"low_power", "low power", "low power mode":
			render_distance = 260.0
			chunk_load_radius = 1
			particles_mode = "Minimal"
			effects_mode = "Low Spark"
			power_mode = "Low Power Mode"
			shadows_mode = "Off"
			return "Applied [Low Power Mode] preset (260m render, 3x3 chunks, Low Spark, 30 FPS battery cap)."
		"low_spark", "low spark":
			render_distance = 500.0
			chunk_load_radius = 2
			particles_mode = "Decreased"
			effects_mode = "Low Spark"
			power_mode = "Balanced"
			shadows_mode = "Low"
			return "Applied [Low Spark] preset (subtle VFX sparks, 500m render, 5x5 chunks)."
		"effect", "effect mode", "high":
			render_distance = 1000.0
			chunk_load_radius = 3
			particles_mode = "All"
			effects_mode = "High (Effect Mode)"
			power_mode = "High Fidelity"
			shadows_mode = "High"
			return "Applied [Effect Mode] preset (maximum particles, bloom glow, 1000m render, 7x7 chunks)."
		"ultra":
			render_distance = 1200.0
			chunk_load_radius = 4
			particles_mode = "All"
			effects_mode = "High (Effect Mode)"
			power_mode = "High Fidelity"
			shadows_mode = "High"
			return "Applied [Ultra] preset (1200m render, 9x9 chunks, full VFX & shadows)."
		_:
			render_distance = 750.0
			chunk_load_radius = 2
			particles_mode = "All"
			effects_mode = "Balanced"
			power_mode = "Balanced"
			shadows_mode = "High"
			return "Applied [Balanced] preset (750m render, 5x5 chunks, balanced VFX)."

func apply_all(player: PlayerController, world: WorldManager, optimizer: LowSpecMemoryAndHDDOptimizer, dialogue_sys: DialogueAndVoiceSystem) -> void:
	# 1. Player controls, FOV & Creative Mode
	if player:
		player.mouse_sensitivity = 0.0028 * clampf(mouse_sensitivity, 0.1, 3.0)
		player.controller_look_speed = 2.6 * clampf(controller_sensitivity, 0.5, 4.0)
		player.invert_y = invert_y
		player.base_fov = clampf(camera_fov, 60.0, 110.0)
		player.set_camera_perspective(camera_view)
		if player.camera:
			player.camera.far = clampf(render_distance, 150.0, 1200.0)
		player.set_creative_mode(creative_mode)

	# 2. World Render Distance, Chunk Radius, Shadows, Fog & Effect Mode Glow
	if world:
		var new_r := clampi(chunk_load_radius, 1, 4)
		if world.chunk_load_radius != new_r:
			world.chunk_load_radius = new_r
			world.last_player_chunk = Vector2i(99999, 99999) # Force chunk ring refresh
			if player:
				world.update_chunks_around(player.global_position)
		if world.sun_light:
			world.sun_light.shadow_enabled = (shadows_mode != "Off") and (power_mode != "Low Power Mode")
			world.sun_light.directional_shadow_max_distance = 160.0 if shadows_mode == "High" else 70.0
		if world.world_env and world.world_env.environment:
			var env := world.world_env.environment
			env.glow_enabled = (effects_mode == "High (Effect Mode)") and (power_mode != "Low Power Mode")
			env.glow_intensity = 0.75 if effects_mode == "High (Effect Mode)" else 0.0
			env.fog_enabled = power_mode != "Low Power Mode"
			env.fog_density = clampf(1.8 / maxf(render_distance, 150.0), 0.0008, 0.009)

	# 3. Optimizer chunk budget & Low Power Mode FPS cap
	if optimizer:
		var side := (clampi(chunk_load_radius, 1, 4) * 2) + 1
		optimizer.custom_max_chunks = side * side
	if power_mode == "Low Power Mode":
		Engine.max_fps = 30
	elif power_mode == "Balanced":
		Engine.max_fps = 60
	else:
		Engine.max_fps = 0 # Uncapped

	# 4. Voice TTS toggle
	if dialogue_sys:
		dialogue_sys.tts_enabled = tts_voices_enabled
		if not tts_voices_enabled:
			DisplayServer.tts_stop()

	_save_dirty = true
	_save_debounce_timer = 0.45
	settings_changed.emit()

func save_settings() -> void:
	_save_dirty = false
	var cfg := ConfigFile.new()
	cfg.set_value("controls", "mouse_sensitivity", mouse_sensitivity)
	cfg.set_value("controls", "controller_sensitivity", controller_sensitivity)
	cfg.set_value("controls", "invert_y", invert_y)
	cfg.set_value("controls", "camera_fov", camera_fov)
	cfg.set_value("controls", "camera_view", camera_view)
	cfg.set_value("controls", "tts_voices_enabled", tts_voices_enabled)
	cfg.set_value("video", "render_distance", render_distance)
	cfg.set_value("video", "chunk_load_radius", chunk_load_radius)
	cfg.set_value("video", "particles_mode", particles_mode)
	cfg.set_value("video", "effects_mode", effects_mode)
	cfg.set_value("video", "power_mode", power_mode)
	cfg.set_value("video", "shadows_mode", shadows_mode)
	cfg.set_value("gameplay", "creative_mode", creative_mode)
	cfg.save(SETTINGS_PATH)

func load_settings() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SETTINGS_PATH) != OK:
		return
	mouse_sensitivity = float(cfg.get_value("controls", "mouse_sensitivity", 1.0))
	controller_sensitivity = float(cfg.get_value("controls", "controller_sensitivity", 1.0))
	invert_y = bool(cfg.get_value("controls", "invert_y", false))
	camera_fov = float(cfg.get_value("controls", "camera_fov", 75.0))
	camera_view = int(cfg.get_value("controls", "camera_view", 1))
	tts_voices_enabled = bool(cfg.get_value("controls", "tts_voices_enabled", true))
	render_distance = float(cfg.get_value("video", "render_distance", 900.0))
	chunk_load_radius = int(cfg.get_value("video", "chunk_load_radius", 2))
	particles_mode = String(cfg.get_value("video", "particles_mode", "All"))
	effects_mode = String(cfg.get_value("video", "effects_mode", "High (Effect Mode)"))
	power_mode = String(cfg.get_value("video", "power_mode", "Balanced"))
	shadows_mode = String(cfg.get_value("video", "shadows_mode", "High"))
	creative_mode = bool(cfg.get_value("gameplay", "creative_mode", false))
