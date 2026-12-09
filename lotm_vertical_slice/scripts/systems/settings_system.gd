class_name SettingsSystem
extends Node

## Roblox + Minecraft Style Settings System:
## - Controls: Mouse Sensitivity, Controller Sensitivity, Invert Y, Camera FOV, Voice TTS
## - Video / Chunk / FX: Render Distance, Chunk Loading Radius (1..4), Particles Mode,
##   Special Effects Mode (Effect Mode / Balanced / Low Spark / Off), Power Mode (Low Power Mode), Shadows
## - Gameplay: Minecraft-style Creative Mode toggle
## - Controller: industry-standard gamepad menu (see ControllerConfig): per-action remapping,
##   layout presets, separate X/Y look + ADS sensitivity, invert X/Y, inner/outer deadzones,
##   response curve, trigger threshold, Southpaw, flip bumpers/triggers, toggle/hold sprint,
##   crouch & aim, vibration + intensity, aim assist, button-prompt glyph style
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
var chunk_load_radius: int = 3              # 1 (3x3) .. 6 (13x13) for 24x24m chunks
var particles_mode: String = "All"
var effects_mode: String = "High (Effect Mode)"
var power_mode: String = "Balanced"
var shadows_mode: String = "High"

# Minecraft-style Creative Mode
var creative_mode: bool = false

# Industry-standard Controller Settings (ControllerConfig holds the data + math)
var pad_layout_preset: String = "Default"
var pad_bindings: Dictionary = ControllerConfig.default_bindings()
var pad_look_sens_x: float = ControllerConfig.DEFAULT_LOOK_SENS   # 0.25 .. 4.0
var pad_look_sens_y: float = ControllerConfig.DEFAULT_LOOK_SENS   # 0.25 .. 4.0
var pad_ads_sens: float = ControllerConfig.DEFAULT_ADS_SENS       # 0.25 .. 1.5
var pad_invert_x: bool = false
var pad_invert_y: bool = false
var pad_left_deadzone: float = ControllerConfig.DEFAULT_LEFT_DEADZONE    # 0.0 .. 0.4
var pad_right_deadzone: float = ControllerConfig.DEFAULT_RIGHT_DEADZONE  # 0.0 .. 0.4
var pad_outer_deadzone: float = ControllerConfig.DEFAULT_OUTER_DEADZONE  # 0.7 .. 1.0
var pad_response_curve: String = ControllerConfig.DEFAULT_CURVE
var pad_trigger_threshold: float = ControllerConfig.DEFAULT_TRIGGER_THRESHOLD  # 0.05 .. 0.9
var pad_southpaw: bool = false
var pad_flip_bumpers_triggers: bool = false
var pad_sprint_mode: String = "Toggle"
var pad_crouch_mode: String = "Hold"
var pad_aim_mode: String = "Hold"
var pad_vibration_enabled: bool = true
var pad_vibration_strength: float = ControllerConfig.DEFAULT_VIBRATION  # 0.0 .. 1.0
var pad_aim_assist: String = ControllerConfig.DEFAULT_AIM_ASSIST
var pad_button_prompts: String = "Auto-Detect"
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
			chunk_load_radius = 2
			particles_mode = "Minimal"
			effects_mode = "Low Spark"
			power_mode = "Low Power Mode"
			shadows_mode = "Off"
			return "Applied [Low Power Mode] preset (260m render, 5x5 chunks, Low Spark, 30 FPS battery cap)."
		"low_spark", "low spark":
			render_distance = 500.0
			chunk_load_radius = 3
			particles_mode = "Decreased"
			effects_mode = "Low Spark"
			power_mode = "Balanced"
			shadows_mode = "Low"
			return "Applied [Low Spark] preset (subtle VFX sparks, 500m render, 7x7 chunks)."
		"effect", "effect mode", "high":
			render_distance = 1000.0
			chunk_load_radius = 4
			particles_mode = "All"
			effects_mode = "High (Effect Mode)"
			power_mode = "High Fidelity"
			shadows_mode = "High"
			return "Applied [Effect Mode] preset (maximum particles, bloom glow, 1000m render, 9x9 chunks)."
		"ultra":
			render_distance = 1200.0
			chunk_load_radius = 5
			particles_mode = "All"
			effects_mode = "High (Effect Mode)"
			power_mode = "High Fidelity"
			shadows_mode = "High"
			return "Applied [Ultra] preset (1200m render, 11x11 chunks, full VFX & shadows)."
		_:
			render_distance = 750.0
			chunk_load_radius = 3
			particles_mode = "All"
			effects_mode = "Balanced"
			power_mode = "Balanced"
			shadows_mode = "High"
			return "Applied [Balanced] preset (750m render, 7x7 chunks, balanced VFX)."

func apply_all(player: PlayerController, world: WorldManager, optimizer: LowSpecMemoryAndHDDOptimizer, dialogue_sys: DialogueAndVoiceSystem) -> void:
	# 1. Player controls, FOV & Creative Mode
	if player:
		player.mouse_sensitivity = 0.0028 * clampf(mouse_sensitivity, 0.1, 3.0)
		player.controller_look_speed = 2.6 * clampf(controller_sensitivity, 0.5, 4.0)
		apply_controller(player)
		player.invert_y = invert_y
		player.base_fov = clampf(camera_fov, 60.0, 110.0)
		player.set_camera_perspective(camera_view)
		if player.camera:
			player.camera.far = clampf(render_distance, 150.0, 1200.0)
		player.set_creative_mode(creative_mode)

	# 2. World Render Distance, Chunk Radius, Shadows, Fog & Effect Mode Glow
	if world:
		var new_r := clampi(chunk_load_radius, 1, 6)
		var desired_res := 8 if power_mode == "Low Power Mode" else 12
		if world.chunk_mesh_grid_res != desired_res:
			world.chunk_mesh_grid_res = desired_res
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
		var side := (clampi(chunk_load_radius, 1, 6) * 2) + 1
		optimizer.max_chunk_builds_per_frame = 1 if (power_mode == "Low Power Mode" or optimizer.is_8gb_hdd_profile_active) else 2
		optimizer.custom_max_chunks = clampi(side * side, 9, 64 if (optimizer.is_8gb_hdd_profile_active and power_mode == "Low Power Mode") else 169)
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

## Push every controller option onto the player (called from apply_all and on rebind).
func apply_controller(player: PlayerController) -> void:
	if player == null:
		return
	player.pad_bindings = ControllerConfig.sanitize_bindings(pad_bindings)
	player.pad_look_sens_x = clampf(pad_look_sens_x, 0.25, 4.0)
	player.pad_look_sens_y = clampf(pad_look_sens_y, 0.25, 4.0)
	player.pad_ads_sens = clampf(pad_ads_sens, 0.25, 1.5)
	player.pad_invert_x = pad_invert_x
	player.pad_invert_y = pad_invert_y
	player.pad_left_deadzone = clampf(pad_left_deadzone, 0.0, 0.4)
	player.pad_right_deadzone = clampf(pad_right_deadzone, 0.0, 0.4)
	player.pad_outer_deadzone = clampf(pad_outer_deadzone, 0.7, 1.0)
	player.pad_response_curve = pad_response_curve if ControllerConfig.RESPONSE_CURVES.has(pad_response_curve) else ControllerConfig.DEFAULT_CURVE
	player.pad_trigger_threshold = clampf(pad_trigger_threshold, 0.05, 0.9)
	player.pad_southpaw = pad_southpaw
	player.pad_flip_bumpers_triggers = pad_flip_bumpers_triggers
	player.pad_sprint_hold = pad_sprint_mode == "Hold"
	player.pad_crouch_toggle = pad_crouch_mode == "Toggle"
	player.pad_aim_toggle = pad_aim_mode == "Toggle"
	player.pad_vibration_strength = clampf(pad_vibration_strength, 0.0, 1.0) if pad_vibration_enabled else 0.0
	player.pad_aim_assist_strength = ControllerConfig.aim_assist_strength(pad_aim_assist)

func apply_controller_preset(preset: String) -> void:
	if not ControllerConfig.LAYOUT_PRESETS.has(preset):
		preset = "Default"
	pad_layout_preset = preset
	pad_bindings = ControllerConfig.preset_bindings(preset)

func rebind_pad_action(action: String, button: int) -> void:
	pad_bindings = ControllerConfig.rebind(pad_bindings, action, button)
	pad_layout_preset = "Custom"

## "Reset to Defaults" for the Controller tab only (graphics/audio untouched).
func reset_controller_defaults() -> void:
	pad_layout_preset = "Default"
	pad_bindings = ControllerConfig.default_bindings()
	pad_look_sens_x = ControllerConfig.DEFAULT_LOOK_SENS
	pad_look_sens_y = ControllerConfig.DEFAULT_LOOK_SENS
	pad_ads_sens = ControllerConfig.DEFAULT_ADS_SENS
	pad_invert_x = false
	pad_invert_y = false
	pad_left_deadzone = ControllerConfig.DEFAULT_LEFT_DEADZONE
	pad_right_deadzone = ControllerConfig.DEFAULT_RIGHT_DEADZONE
	pad_outer_deadzone = ControllerConfig.DEFAULT_OUTER_DEADZONE
	pad_response_curve = ControllerConfig.DEFAULT_CURVE
	pad_trigger_threshold = ControllerConfig.DEFAULT_TRIGGER_THRESHOLD
	pad_southpaw = false
	pad_flip_bumpers_triggers = false
	pad_sprint_mode = "Toggle"
	pad_crouch_mode = "Hold"
	pad_aim_mode = "Hold"
	pad_vibration_enabled = true
	pad_vibration_strength = ControllerConfig.DEFAULT_VIBRATION
	pad_aim_assist = ControllerConfig.DEFAULT_AIM_ASSIST
	pad_button_prompts = "Auto-Detect"
	controller_sensitivity = 1.0

func get_prompt_style() -> String:
	if pad_button_prompts != "Auto-Detect":
		return pad_button_prompts
	var pads := Input.get_connected_joypads()
	if pads.is_empty():
		return "Xbox"
	return ControllerConfig.detect_prompt_style(Input.get_joy_name(pads[0]))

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
	cfg.set_value("controller", "layout_preset", pad_layout_preset)
	cfg.set_value("controller", "bindings", pad_bindings)
	cfg.set_value("controller", "look_sens_x", pad_look_sens_x)
	cfg.set_value("controller", "look_sens_y", pad_look_sens_y)
	cfg.set_value("controller", "ads_sens", pad_ads_sens)
	cfg.set_value("controller", "invert_x", pad_invert_x)
	cfg.set_value("controller", "invert_y", pad_invert_y)
	cfg.set_value("controller", "left_deadzone", pad_left_deadzone)
	cfg.set_value("controller", "right_deadzone", pad_right_deadzone)
	cfg.set_value("controller", "outer_deadzone", pad_outer_deadzone)
	cfg.set_value("controller", "response_curve", pad_response_curve)
	cfg.set_value("controller", "trigger_threshold", pad_trigger_threshold)
	cfg.set_value("controller", "southpaw", pad_southpaw)
	cfg.set_value("controller", "flip_bumpers_triggers", pad_flip_bumpers_triggers)
	cfg.set_value("controller", "sprint_mode", pad_sprint_mode)
	cfg.set_value("controller", "crouch_mode", pad_crouch_mode)
	cfg.set_value("controller", "aim_mode", pad_aim_mode)
	cfg.set_value("controller", "vibration_enabled", pad_vibration_enabled)
	cfg.set_value("controller", "vibration_strength", pad_vibration_strength)
	cfg.set_value("controller", "aim_assist", pad_aim_assist)
	cfg.set_value("controller", "button_prompts", pad_button_prompts)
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
	chunk_load_radius = clampi(int(cfg.get_value("video", "chunk_load_radius", 3)), 1, 6)
	particles_mode = String(cfg.get_value("video", "particles_mode", "All"))
	effects_mode = String(cfg.get_value("video", "effects_mode", "High (Effect Mode)"))
	power_mode = String(cfg.get_value("video", "power_mode", "Balanced"))
	shadows_mode = String(cfg.get_value("video", "shadows_mode", "High"))
	creative_mode = bool(cfg.get_value("gameplay", "creative_mode", false))
	pad_layout_preset = String(cfg.get_value("controller", "layout_preset", "Default"))
	pad_bindings = ControllerConfig.sanitize_bindings(cfg.get_value("controller", "bindings", {}))
	pad_look_sens_x = float(cfg.get_value("controller", "look_sens_x", ControllerConfig.DEFAULT_LOOK_SENS))
	pad_look_sens_y = float(cfg.get_value("controller", "look_sens_y", ControllerConfig.DEFAULT_LOOK_SENS))
	pad_ads_sens = float(cfg.get_value("controller", "ads_sens", ControllerConfig.DEFAULT_ADS_SENS))
	pad_invert_x = bool(cfg.get_value("controller", "invert_x", false))
	# Older saves stored a single shared invert flag under [controls]; honour it for the pad.
	pad_invert_y = bool(cfg.get_value("controller", "invert_y", invert_y))
	pad_left_deadzone = float(cfg.get_value("controller", "left_deadzone", ControllerConfig.DEFAULT_LEFT_DEADZONE))
	pad_right_deadzone = float(cfg.get_value("controller", "right_deadzone", ControllerConfig.DEFAULT_RIGHT_DEADZONE))
	pad_outer_deadzone = float(cfg.get_value("controller", "outer_deadzone", ControllerConfig.DEFAULT_OUTER_DEADZONE))
	pad_response_curve = String(cfg.get_value("controller", "response_curve", ControllerConfig.DEFAULT_CURVE))
	pad_trigger_threshold = float(cfg.get_value("controller", "trigger_threshold", ControllerConfig.DEFAULT_TRIGGER_THRESHOLD))
	pad_southpaw = bool(cfg.get_value("controller", "southpaw", false))
	pad_flip_bumpers_triggers = bool(cfg.get_value("controller", "flip_bumpers_triggers", false))
	pad_sprint_mode = String(cfg.get_value("controller", "sprint_mode", "Toggle"))
	pad_crouch_mode = String(cfg.get_value("controller", "crouch_mode", "Hold"))
	pad_aim_mode = String(cfg.get_value("controller", "aim_mode", "Hold"))
	pad_vibration_enabled = bool(cfg.get_value("controller", "vibration_enabled", true))
	pad_vibration_strength = float(cfg.get_value("controller", "vibration_strength", ControllerConfig.DEFAULT_VIBRATION))
	pad_aim_assist = String(cfg.get_value("controller", "aim_assist", ControllerConfig.DEFAULT_AIM_ASSIST))
	pad_button_prompts = String(cfg.get_value("controller", "button_prompts", "Auto-Detect"))
