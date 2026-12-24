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
const EFFECTS_MODES: Array[String] = ["High-Res Effects", "High (Effect Mode)", "Balanced", "Low Spark", "Off"]
const POWER_MODES: Array[String] = ["High Fidelity", "Balanced", "Low Power Mode"]
const SHADOWS_MODES: Array[String] = ["High", "Low", "Off"]
const TOON_OUTLINE_MODES: Array[String] = ["Auto", "On", "Off"]
const GRAPHICS_TIERS: Array[String] = ["low", "balanced", "high", "ultra"]
const AA_MODES: Array[String] = ["Auto (Preset)", "Off", "FXAA", "MSAA 2x + FXAA", "MSAA 4x + FXAA"]
const ANISO_MODES: Array[String] = ["Auto (Preset)", "Off", "4x", "8x", "16x"]
const CAMERA_VIEWS: Array[String] = ["First-Person", "Third-Person Back", "Third-Person Front"]
const DISPLAY_MODES: Array[String] = ["Windowed", "Borderless", "Fullscreen"]
const VSYNC_MODES: Array[String] = ["On", "Off", "Adaptive"]
const FPS_CAPS: Array[String] = ["Auto (Preset)", "30 FPS", "60 FPS", "90 FPS", "120 FPS", "Unlimited"]
const JOIN_POLICIES: Array[String] = ["Everyone", "Room Code Only", "Solo Locked"]
const HUD_MODES: Array[String] = ["always_on", "dynamic", "minimal"]
const HUD_STYLES: Array[String] = ["rpg_hud", "java_edition", "java_classic", "minimal"]
const COLORBLIND_MODES: Array[String] = ["off", "protanopia", "deuteranopia", "tritanopia"]
const KEYBOARD_PRESETS: Array[String] = ["default", "minecraft"]
const VR_LOCOMOTION_MODES: Array[String] = ["smooth", "teleport"]
const VR_TURN_MODES: Array[String] = ["snap", "smooth"]
const VR_SNAP_TURN_ANGLES: Array[String] = ["30", "45", "60"]
const PLAYER_VOICE_PROFILES: Array[String] = [
	"heroic_baritone", "spirited_alto", "seasoned_veteran", "swift_rogue", "arcane_mystic", "custom_user"
]
const MODERATION_BLOCKLIST: Array[String] = [
	"damn", "hell", "crap", "shit", "fuck", "bitch", "asshole", "bastard", "dick", "slut", "whore"
]

# Control & Camera Settings
var mouse_sensitivity: float = 1.0          # Multiplier 0.1 .. 3.0
var mouse_ads_sensitivity: float = 0.65     # Multiplier while holding RMB Aim (0.2 .. 1.5)
var mouse_smoothing: float = 0.25           # 0.0 (raw) .. 0.85 (smooth)
var controller_sensitivity: float = 1.0     # Multiplier 0.5 .. 4.0
var invert_x: bool = false
var invert_y: bool = false
var camera_fov: float = 75.0                # 60 .. 110 degrees
var camera_view: int = 1                    # 0=First-Person, 1=Third-Person Back, 2=Third-Person Front
var camera_distance: float = 4.6            # 2.4 .. 8.0 meters
var camera_shoulder_offset: float = 0.55    # -1.1 .. 1.1 meters (Left .. Right shoulder)
var camera_bob_strength: float = 1.0        # 0.0 .. 1.0
var keyboard_preset: String = "default"
var shift_lock_enabled: bool = true         # [Left Alt] toggle between locked look & free cursor
var tts_voices_enabled: bool = true

# Video, Display, Chunks, Particles & Power Settings (ARK + Chunk Streaming + Stylized HD Pipeline)
var display_mode: String = "Windowed"
var vsync_mode: String = "On"
var fps_cap_mode: String = "60 FPS"
var render_scale: float = 1.0               # 0.50 .. 1.00
var auto_render_scale: bool = true
var gamma_brightness: float = 1.0           # 0.70 .. 1.60
var fog_enabled: bool = true
var render_distance: float = 900.0          # 150 .. 1200 meters
var chunk_load_radius: int = 2              # 1 (3x3) .. 6 (13x13) for 24x24m chunks; default 2 (5x5)
var particles_mode: String = "All"
var effects_mode: String = "Balanced"
var power_mode: String = "Balanced"
var shadows_mode: String = "High"
var toon_outline_mode: String = "Auto"
var graphics_tier: String = "balanced"      # low / balanced / high / ultra
var aa_mode: String = "Auto (Preset)"
var anisotropic_mode: String = "Auto (Preset)"
var ssao_hd_enabled: bool = true

# Audio, Real-Life Voices & Accessibility Settings
var master_volume: float = 1.0              # 0.0 .. 1.0
var music_volume: float = 0.75              # 0.0 .. 1.0
var sfx_volume: float = 0.90                # 0.0 .. 1.0
var voice_volume: float = 0.85              # 0.0 .. 1.0
var ambient_whispers_enabled: bool = false
var ambient_npc_chatter_enabled: bool = false
var ambient_volume: float = 0.45            # 0.0 .. 1.0
var voice_rate_scale: float = 1.0           # 0.75 .. 1.35
var player_voice_profile: String = "heroic_baritone"
var custom_voice_pack: String = ""
var player_voice_pitch: float = 1.0         # 0.80 .. 1.25
var prefer_real_human_voices: bool = true
var subtitles_enabled: bool = true
var subtitle_bg_opacity: float = 0.78       # 0.35 .. 0.95
var directional_audio_captions: bool = true
var colorblind_mode: String = "off"         # off / protanopia / deuteranopia / tritanopia
var reduced_motion: bool = false
var high_contrast_hud: bool = true
var combat_cues_enabled: bool = true
var camera_shake_enabled: bool = true
var camera_shake_scale: float = 1.0         # 0.0 .. 1.0
var ui_scale_factor: float = 1.0            # 0.85 .. 1.35
var caption_text_size: int = 16
var diagnostics_enabled: bool = false

# HUD, Telemetry & Pause Behavior
var hud_mode: String = "always_on"          # always_on / dynamic / minimal
var hud_style: String = "rpg_hud"           # rpg_hud / java_edition / java_classic / minimal
var hud_opacity: float = 0.95               # 0.40 .. 1.00
var show_minimap: bool = true
var show_controls_legend: bool = true
var show_crosshair: bool = true
var show_performance_stats: bool = false
var ui_scale: float = 1.0                   # 0.85 .. 1.35
var auto_pause_in_menu: bool = true

# Moderated Session Safety & Privacy Settings
var safe_chat_filter: bool = true
var streamer_privacy_mode: bool = false
var multiplayer_join_policy: String = "Room Code Only"

# Gameplay & Tutorial State
var creative_mode: bool = false
var tutorial_completed: bool = false

# VR / OpenXR Settings (Oculus / Meta Quest, Valve Index, HTC Vive, Pico & OpenXR)
var vr_enabled: bool = true
var vr_locomotion_mode: String = "smooth"
var vr_turn_mode: String = "snap"
var vr_snap_turn_angle: float = 45.0
var vr_comfort_vignette: bool = true
var vr_seated_mode: bool = false
var vr_height_offset: float = 0.0
var vr_world_scale: float = 1.0
var vr_hud_distance: float = 1.8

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
static var _safe_regex: RegEx = null

static func filter_safe_text(raw: String, enabled: bool = true) -> String:
	if not enabled or raw.is_empty():
		return raw
	if _safe_regex == null:
		_safe_regex = RegEx.new()
		_safe_regex.compile("(?i)\\b(" + "|".join(MODERATION_BLOCKLIST) + ")\\b")
	return _safe_regex.sub(raw, "***", true)

func _ready() -> void:
	ensure_arrow_movement_bindings()
	load_settings()

func _process(delta: float) -> void:
	if _save_dirty:
		_save_debounce_timer -= delta
		if _save_debounce_timer <= 0.0:
			save_settings()

func _exit_tree() -> void:
	if _save_dirty:
		save_settings()

func is_high_res_effects() -> bool:
	return effects_mode == "High-Res Effects" and power_mode != "Low Power Mode"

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
		"High-Res Effects":
			return 1.40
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
		"High-Res Effects":
			return 3.4
		"High (Effect Mode)":
			return 2.8
		"Balanced":
			return 2.0
		"Low Spark":
			return 0.75
		_:
			return 0.0

func resolve_effective_graphics_tier() -> String:
	if power_mode == "Low Power Mode" or effects_mode == "Off":
		return "low"
	if graphics_tier == "ultra" and power_mode == "High Fidelity" and effects_mode == "High-Res Effects":
		return "ultra"
	if power_mode == "High Fidelity" or effects_mode == "High-Res Effects" or effects_mode == "High (Effect Mode)":
		return "ultra" if graphics_tier == "ultra" else "high"
	if effects_mode == "Low Spark" or shadows_mode in ["Low", "Off"]:
		return "low"
	return "balanced"

func apply_preset(preset_name: String) -> String:
	var p := preset_name.to_lower().strip_edges()
	match p:
		"low_power", "low power", "low power mode", "low":
			render_distance = 260.0
			chunk_load_radius = 2
			particles_mode = "Minimal"
			effects_mode = "Low Spark"
			power_mode = "Low Power Mode"
			shadows_mode = "Off"
			graphics_tier = "low"
			aa_mode = "Off"
			anisotropic_mode = "Off"
			ssao_hd_enabled = false
			return "Applied [Low Power Mode] preset (260m render, 5x5 chunks, 1024 atlas, 0x MSAA, 30 FPS battery cap)."
		"low_spark", "low spark":
			render_distance = 500.0
			chunk_load_radius = 3
			particles_mode = "Decreased"
			effects_mode = "Low Spark"
			power_mode = "Balanced"
			shadows_mode = "Low"
			graphics_tier = "low"
			aa_mode = "Off"
			anisotropic_mode = "4x"
			ssao_hd_enabled = false
			return "Applied [Low Spark] preset (subtle VFX sparks, 500m render, 7x7 chunks, 1024 shadows)."
		"effect", "effect mode", "high":
			render_distance = 1000.0
			chunk_load_radius = 4
			particles_mode = "All"
			effects_mode = "High (Effect Mode)"
			power_mode = "High Fidelity"
			shadows_mode = "High"
			graphics_tier = "high"
			aa_mode = "Auto (Preset)"
			anisotropic_mode = "16x"
			ssao_hd_enabled = true
			return "Applied [High / Effect Mode] preset (MSAA 2x + FXAA, 16x Aniso, 4096 PCF13 shadows, ACES HDR bloom, 1000m render)."
		"high_res", "high-res", "high res", "high_res_effects":
			render_distance = 1100.0
			chunk_load_radius = 3
			particles_mode = "All"
			effects_mode = "High-Res Effects"
			power_mode = "High Fidelity"
			shadows_mode = "High"
			graphics_tier = "high"
			aa_mode = "Auto (Preset)"
			anisotropic_mode = "16x"
			ssao_hd_enabled = true
			return "Applied [High-Res Effects] preset (MSAA 2x + FXAA, 16x Aniso, 4096 PCF13 shadows, HDR bloom, 1100m render, 7x7 chunks)."
		"ultra":
			render_distance = 1200.0
			chunk_load_radius = 5
			particles_mode = "All"
			effects_mode = "High-Res Effects"
			power_mode = "High Fidelity"
			shadows_mode = "High"
			graphics_tier = "ultra"
			aa_mode = "Auto (Preset)"
			anisotropic_mode = "16x"
			ssao_hd_enabled = true
			return "Applied [Ultra] preset (MSAA 4x + FXAA, 16x Aniso, 4096 PCF13 shadows, ACES HDR bloom & aerial fog, 1200m render, 11x11 chunks)."
		_:
			render_distance = 750.0
			chunk_load_radius = 2
			particles_mode = "All"
			effects_mode = "Balanced"
			power_mode = "Balanced"
			shadows_mode = "High"
			graphics_tier = "balanced"
			aa_mode = "Auto (Preset)"
			anisotropic_mode = "Auto (Preset)"
			ssao_hd_enabled = false
			return "Applied [Balanced] preset (750m render, 5x5 chunks, 2048 shadows, FXAA, 8GB-safe balanced VFX)."

## Configures Viewport AA (MSAA 2x/4x + FXAA), Anisotropic 16x texture sharpness,
## 4096/2048/1024 shadow atlas + soft PCF13 cascade splits, and ACES HDR WorldEnvironment.
## Safe across OpenGL3 (gl_compatibility), Forward+, and headless CI.
func apply_hd_graphics_pipeline(vp: Viewport, sun: DirectionalLight3D, env: Environment) -> Dictionary:
	var tier := resolve_effective_graphics_tier()
	var is_headless := DisplayServer.get_name() == "headless"

	# 1. Anti-Aliasing & Anisotropic Texture Sharpness
	var target_msaa: int = Viewport.MSAA_DISABLED
	var target_fxaa: int = Viewport.SCREEN_SPACE_AA_DISABLED
	match aa_mode:
		"Off":
			target_msaa = Viewport.MSAA_DISABLED
			target_fxaa = Viewport.SCREEN_SPACE_AA_DISABLED
		"FXAA":
			target_msaa = Viewport.MSAA_DISABLED
			target_fxaa = Viewport.SCREEN_SPACE_AA_FXAA
		"MSAA 2x + FXAA":
			target_msaa = Viewport.MSAA_2X
			target_fxaa = Viewport.SCREEN_SPACE_AA_FXAA
		"MSAA 4x + FXAA":
			target_msaa = Viewport.MSAA_4X
			target_fxaa = Viewport.SCREEN_SPACE_AA_FXAA
		_:
			if tier == "ultra":
				target_msaa = Viewport.MSAA_4X
				target_fxaa = Viewport.SCREEN_SPACE_AA_FXAA
			elif tier == "high":
				target_msaa = Viewport.MSAA_2X
				target_fxaa = Viewport.SCREEN_SPACE_AA_FXAA
			elif tier == "balanced":
				target_msaa = Viewport.MSAA_DISABLED
				target_fxaa = Viewport.SCREEN_SPACE_AA_FXAA
			else:
				target_msaa = Viewport.MSAA_DISABLED
				target_fxaa = Viewport.SCREEN_SPACE_AA_DISABLED

	var aniso_enum: int = 2 # 4x default on Balanced
	match anisotropic_mode:
		"Off":
			aniso_enum = 0
		"4x":
			aniso_enum = 2
		"8x":
			aniso_enum = 3
		"16x":
			aniso_enum = 4
		_:
			if tier == "ultra" or tier == "high":
				aniso_enum = 4 # 16x anisotropic filtering
			elif tier == "balanced":
				aniso_enum = 2 # 4x anisotropic filtering (8GB safe)
			else:
				aniso_enum = 0

	ProjectSettings.set_setting("rendering/textures/default_filters/anisotropic_filtering_level", aniso_enum)
	if vp != null:
		vp.msaa_3d = target_msaa as Viewport.MSAA
		vp.screen_space_aa = target_fxaa as Viewport.ScreenSpaceAA

	# 2. Directional Shadow Atlas (4096 High/Ultra, 2048 Balanced, 1024 Low) & Soft PCF13 Cascades
	var shadow_atlas_size: int = 4096 if (tier == "ultra" or tier == "high") else (2048 if tier == "balanced" else 1024)
	var soft_filter_q: int = RenderingServer.SHADOW_QUALITY_SOFT_HIGH if (tier == "ultra" or tier == "high") else (RenderingServer.SHADOW_QUALITY_SOFT_LOW if tier == "balanced" else RenderingServer.SHADOW_QUALITY_HARD)
	if not is_headless:
		RenderingServer.directional_shadow_atlas_set_size(shadow_atlas_size, true)
		RenderingServer.directional_soft_shadow_filter_set_quality(soft_filter_q as RenderingServer.ShadowQuality)
		RenderingServer.positional_soft_shadow_filter_set_quality(soft_filter_q as RenderingServer.ShadowQuality)

	if sun != null:
		var shadows_on: bool = (shadows_mode != "Off") and (power_mode != "Low Power Mode")
		sun.shadow_enabled = shadows_on
		sun.set_meta("shadow_atlas_size", shadow_atlas_size)
		sun.set_meta("shadow_filter_quality", soft_filter_q)
		if tier == "ultra" or tier == "high":
			sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
			sun.directional_shadow_blend_splits = true
			sun.directional_shadow_split_1 = 0.065
			sun.directional_shadow_split_2 = 0.19
			sun.directional_shadow_split_3 = 0.45
			sun.directional_shadow_max_distance = 275.0 if tier == "ultra" else 225.0
			sun.shadow_bias = 0.026
			sun.shadow_normal_bias = 1.35
			sun.shadow_blur = 1.15
		elif tier == "balanced":
			sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
			sun.directional_shadow_blend_splits = false
			sun.directional_shadow_split_1 = 0.08
			sun.directional_shadow_split_2 = 0.22
			sun.directional_shadow_split_3 = 0.48
			sun.directional_shadow_max_distance = 155.0
			sun.shadow_bias = 0.04
			sun.shadow_normal_bias = 1.60
			sun.shadow_blur = 1.0
		else:
			sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
			sun.directional_shadow_blend_splits = false
			sun.directional_shadow_max_distance = 68.0
			sun.shadow_bias = 0.05
			sun.shadow_normal_bias = 1.80
			sun.shadow_blur = 0.85

	# 3. WorldEnvironment Post-Processing (ACES Filmic, Calibrated HDR Bloom, Aerial Perspective Fog, SSAO)
	if env != null:
		ToonMaterialLibrary.apply_environment_preset(env, tier)
		if not ssao_hd_enabled:
			env.ssao_enabled = false
		if power_mode == "Low Power Mode" or effects_mode == "Off":
			env.glow_enabled = false
			env.glow_intensity = 0.0
		elif tier == "ultra" or tier == "high":
			env.glow_enabled = true
			env.glow_normalized = true
			env.glow_hdr_threshold = 1.28
			env.glow_hdr_scale = 1.32
			env.glow_intensity = 0.56 if tier == "ultra" else (0.50 if effects_mode == "High-Res Effects" else 0.42)
			env.glow_bloom = 0.08 if tier == "ultra" else 0.06
		env.fog_enabled = fog_enabled and (power_mode != "Low Power Mode")
		if env.fog_enabled:
			env.fog_density = clampf(1.8 / maxf(render_distance, 150.0), 0.0008, 0.009)
			env.fog_aerial_perspective = 0.54 if tier == "ultra" else (0.44 if tier == "high" else 0.24)
			env.fog_sun_scatter = 0.22 if (tier == "ultra" or tier == "high") else 0.08
		env.adjustment_enabled = true
		env.adjustment_brightness = clampf(gamma_brightness, 0.70, 1.60)

	return {
		"tier": tier,
		"msaa_3d": target_msaa,
		"screen_space_aa": target_fxaa,
		"anisotropic_enum": aniso_enum,
		"shadow_atlas_size": shadow_atlas_size,
		"shadow_filter_quality": soft_filter_q,
	}

func apply_all(
	player: PlayerController,
	world: WorldManager,
	optimizer: LowSpecMemoryAndHDDOptimizer,
	dialogue_sys: DialogueAndVoiceSystem,
	crossplay: OnlineCrossplayAndMobileSystem = null
) -> void:
	# 1. Player controls, FOV, Camera Distance, Head-Bob, Shift-Lock & Creative Mode
	if player:
		player.mouse_sensitivity = 0.0028 * clampf(mouse_sensitivity, 0.1, 3.0)
		player.mouse_ads_sensitivity = clampf(mouse_ads_sensitivity, 0.2, 1.5)
		player.mouse_smoothing = clampf(mouse_smoothing, 0.0, 0.85)
		player.controller_look_speed = 2.6 * clampf(controller_sensitivity, 0.5, 4.0)
		apply_controller(player)
		player.invert_x = invert_x
		player.invert_y = invert_y
		player.base_fov = clampf(camera_fov, 60.0, 110.0)
		player.camera_distance = clampf(camera_distance, 2.4, 8.0)
		player.camera_shoulder_offset = clampf(camera_shoulder_offset, -1.1, 1.1)
		player.reduced_motion = reduced_motion
		player.camera_bob_strength = 0.0 if reduced_motion else clampf(camera_bob_strength, 0.0, 1.0)
		player.combat_cues_enabled = combat_cues_enabled
		player.camera_shake_enabled = camera_shake_enabled and not reduced_motion
		player.camera_shake_scale = clampf(camera_shake_scale, 0.0, 1.0)
		player.keyboard_preset = keyboard_preset
		apply_keyboard_preset(keyboard_preset)
		player.shift_lock_enabled = shift_lock_enabled
		if not shift_lock_enabled:
			player.shift_lock_active = false
		player.set_camera_perspective(camera_view)
		if player.camera:
			player.camera.far = clampf(render_distance, 150.0, 1200.0)
		player.set_creative_mode(creative_mode)
		if player.vr_xr_manager != null:
			player.vr_xr_manager.apply_vr_settings(self)

	# 2. World Render Distance, Chunk Radius, Shadows, Fog, Gamma, Toon Quality & Stylized HD Pipeline
	var eff_tier: String = resolve_effective_graphics_tier()
	var toon_tier: String = "low_power" if power_mode == "Low Power Mode" else eff_tier
	var outline_override: int = 1 if toon_outline_mode == "On" else (0 if toon_outline_mode == "Off" else -1)
	ToonMaterialLibrary.set_quality_profile(toon_tier, outline_override)
	var active_vp: Viewport = get_viewport() if is_inside_tree() else null
	var sun_ref: DirectionalLight3D = world.sun_light if world != null else null
	var env_ref: Environment = (world.world_env.environment if (world != null and world.world_env != null) else null)
	apply_hd_graphics_pipeline(active_vp, sun_ref, env_ref)
	if world:
		var new_r := clampi(chunk_load_radius, 1, 6)
		var desired_res := 8 if power_mode == "Low Power Mode" else (16 if eff_tier == "ultra" else 12)
		var res_changed := world.chunk_mesh_grid_res != desired_res
		if res_changed:
			world.chunk_mesh_grid_res = desired_res
			world.chunk_lod_levels.clear()
			world._chunk_border_sigs.clear()
		if world.chunk_load_radius != new_r or res_changed:
			world.chunk_load_radius = new_r
			world.last_player_chunk = Vector2i(99999, 99999) # Force chunk ring refresh
			if player:
				world.update_chunks_around(player.global_position)

	# 3. Display Mode, VSync, Render Scale, Optimizer Chunk Budget & FPS Cap
	if DisplayServer.get_name() != "headless":
		match display_mode:
			"Fullscreen":
				DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN)
			"Borderless":
				DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
			_:
				DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
		if player != null and player.vr_xr_manager != null and player.vr_xr_manager.is_vr_active:
			DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
		else:
			match vsync_mode:
				"Off":
					DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
				"Adaptive":
					DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ADAPTIVE)
				_:
					DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED)
	if active_vp != null:
		active_vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
		var target_scale: float = clampf(render_scale, 0.50, 1.0)
		if auto_render_scale and eff_tier != "ultra" and eff_tier != "high":
			var hw_cap: float = HardwareScaler.compute_recommended_3d_scale(active_vp)
			target_scale = minf(target_scale, hw_cap)
		active_vp.scaling_3d_scale = clampf(target_scale, 0.50, 1.0)

	if optimizer:
		var side := (clampi(chunk_load_radius, 1, 6) * 2) + 1
		optimizer.max_chunk_builds_per_frame = 1 if (power_mode == "Low Power Mode" or optimizer.is_8gb_hdd_profile_active) else 2
		optimizer.custom_max_chunks = clampi(side * side, 9, 64 if (optimizer.is_8gb_hdd_profile_active and power_mode == "Low Power Mode") else 169)
		optimizer.set_high_res_vfx_enabled(is_high_res_effects())
	match fps_cap_mode:
		"30 FPS":
			Engine.max_fps = 30
		"60 FPS":
			Engine.max_fps = 60
		"90 FPS":
			Engine.max_fps = 90
		"120 FPS":
			Engine.max_fps = 120
		"Unlimited":
			Engine.max_fps = 0
		_:
			if power_mode == "Low Power Mode":
				Engine.max_fps = 30
			elif power_mode == "Balanced":
				Engine.max_fps = 60
			else:
				Engine.max_fps = 0

	# 4. Audio Bus Volume, Voice TTS & Subtitle Controls
	AudioManager.ensure_audio_buses()
	if AudioManager.instance != null:
		AudioManager.instance.apply_bus_volumes(master_volume, music_volume, sfx_volume, voice_volume, ambient_volume)
	else:
		var bus_vols := {"Master": master_volume, "Music": music_volume, "SFX": sfx_volume, "Voice": voice_volume, "Ambient": ambient_volume}
		for bname in bus_vols.keys():
			var bidx := AudioServer.get_bus_index(String(bname))
			if bidx != -1:
				var bv := clampf(float(bus_vols[bname]), 0.0, 1.0)
				if bv <= 0.005:
					AudioServer.set_bus_mute(bidx, true)
				else:
					AudioServer.set_bus_mute(bidx, false)
					AudioServer.set_bus_volume_db(bidx, linear_to_db(bv))
	if dialogue_sys:
		dialogue_sys.tts_enabled = tts_voices_enabled
		dialogue_sys.voice_volume = clampf(voice_volume * master_volume, 0.0, 1.0)
		dialogue_sys.ambient_whispers_enabled = ambient_whispers_enabled
		dialogue_sys.ambient_volume = clampf(ambient_volume * master_volume, 0.0, 1.0)
		dialogue_sys.voice_rate_scale = clampf(voice_rate_scale, 0.75, 1.35)
		dialogue_sys.subtitles_enabled = subtitles_enabled
		if "ambient_npc_chatter_enabled" in dialogue_sys:
			dialogue_sys.set("ambient_npc_chatter_enabled", ambient_npc_chatter_enabled)
		if "prefer_real_human_voices" in dialogue_sys:
			dialogue_sys.set("prefer_real_human_voices", prefer_real_human_voices)
		if "player_voice_pitch" in dialogue_sys:
			dialogue_sys.set("player_voice_pitch", clampf(player_voice_pitch, 0.80, 1.25))
		if dialogue_sys.has_method("set_player_voice_profile"):
			dialogue_sys.call("set_player_voice_profile", player_voice_profile)
		elif "player_voice_profile" in dialogue_sys:
			dialogue_sys.set("player_voice_profile", player_voice_profile)
		if dialogue_sys.has_method("set_custom_voice_pack"):
			dialogue_sys.call("set_custom_voice_pack", custom_voice_pack)
		elif "custom_voice_pack" in dialogue_sys:
			dialogue_sys.set("custom_voice_pack", custom_voice_pack)
		if (not tts_voices_enabled or dialogue_sys.voice_volume <= 0.005) and AudioManager.tts_available():
			DisplayServer.tts_stop()

	# 5. Session Safety Join Policy
	if crossplay:
		crossplay.join_policy = multiplayer_join_policy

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

static func ensure_arrow_movement_bindings() -> void:
	# Roblox-exact arrow & zoom bindings:
	# Up/Down = forward/back, Left/Right = rotate camera left/right (not strafe), I/O = zoom in/out.
	for erase_pair in [["move_left", KEY_LEFT], ["move_right", KEY_RIGHT]]:
		var act: String = String(erase_pair[0])
		var bad_key: int = int(erase_pair[1])
		if InputMap.has_action(act):
			for ev in InputMap.action_get_events(act):
				if ev is InputEventKey:
					var ek: InputEventKey = ev as InputEventKey
					if ek.keycode == bad_key or ek.physical_keycode == bad_key:
						InputMap.action_erase_event(act, ev)
	for pair in [
		["move_forward", KEY_UP],
		["move_back", KEY_DOWN],
		["camera_rotate_left", KEY_LEFT],
		["camera_rotate_right", KEY_RIGHT],
		["camera_zoom_in", KEY_I],
		["camera_zoom_out", KEY_O],
	]:
		var action_name: String = String(pair[0])
		var bind_key: int = int(pair[1])
		if not InputMap.has_action(action_name):
			InputMap.add_action(action_name)
		var has_key: bool = false
		for ev in InputMap.action_get_events(action_name):
			if ev is InputEventKey:
				var ek: InputEventKey = ev as InputEventKey
				if ek.keycode == bind_key or ek.physical_keycode == bind_key:
					has_key = true
					break
		if not has_key:
			var kev := InputEventKey.new()
			kev.physical_keycode = bind_key as Key
			kev.keycode = bind_key as Key
			InputMap.action_add_event(action_name, kev)

func apply_keyboard_preset(preset_name: String) -> void:
	ensure_arrow_movement_bindings()
	var target := preset_name.to_lower().strip_edges()
	keyboard_preset = "minecraft" if target == "minecraft" else "default"
	var crouch_key := KEY_SHIFT if keyboard_preset == "minecraft" else KEY_CTRL
	var sprint_key := KEY_CTRL if keyboard_preset == "minecraft" else KEY_SHIFT
	for pair in [["crouch", crouch_key], ["sprint", sprint_key]]:
		var action_name: String = String(pair[0])
		var kcode: int = int(pair[1])
		if not InputMap.has_action(action_name):
			InputMap.add_action(action_name)
		var existing := InputMap.action_get_events(action_name)
		for ev in existing:
			if ev is InputEventKey:
				InputMap.action_erase_event(action_name, ev)
		var kev := InputEventKey.new()
		kev.physical_keycode = kcode as Key
		kev.keycode = kcode as Key
		InputMap.action_add_event(action_name, kev)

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

## Reset every tab (General, Video, Audio, HUD, Safety & Controller) back to shipped defaults.
func reset_camera_mouse_defaults() -> void:
	mouse_sensitivity = 1.0
	mouse_ads_sensitivity = 0.65
	mouse_smoothing = 0.25
	controller_sensitivity = 1.0
	invert_x = false
	invert_y = false
	camera_fov = 75.0
	camera_view = 1
	camera_distance = 4.6
	camera_shoulder_offset = 0.55
	camera_bob_strength = 1.0
	_save_dirty = true
	_save_debounce_timer = 0.1
	settings_changed.emit()

func reset_all_defaults() -> void:
	mouse_sensitivity = 1.0
	mouse_ads_sensitivity = 0.65
	mouse_smoothing = 0.25
	controller_sensitivity = 1.0
	invert_x = false
	invert_y = false
	camera_fov = 75.0
	camera_view = 1
	camera_distance = 4.6
	camera_shoulder_offset = 0.55
	camera_bob_strength = 1.0
	keyboard_preset = "default"
	apply_keyboard_preset("default")
	shift_lock_enabled = true
	tts_voices_enabled = true
	display_mode = "Windowed"
	vsync_mode = "On"
	fps_cap_mode = "60 FPS"
	render_scale = 1.0
	auto_render_scale = true
	gamma_brightness = 1.0
	fog_enabled = true
	render_distance = 900.0
	chunk_load_radius = 2
	particles_mode = "All"
	effects_mode = "Balanced"
	power_mode = "Balanced"
	shadows_mode = "High"
	toon_outline_mode = "Auto"
	graphics_tier = "balanced"
	aa_mode = "Auto (Preset)"
	anisotropic_mode = "Auto (Preset)"
	ssao_hd_enabled = true
	master_volume = 1.0
	music_volume = 0.75
	sfx_volume = 0.90
	voice_volume = 0.85
	ambient_whispers_enabled = false
	ambient_npc_chatter_enabled = false
	ambient_volume = 0.45
	voice_rate_scale = 1.0
	player_voice_profile = "heroic_baritone"
	custom_voice_pack = ""
	player_voice_pitch = 1.0
	prefer_real_human_voices = true
	subtitles_enabled = true
	subtitle_bg_opacity = 0.78
	directional_audio_captions = true
	colorblind_mode = "off"
	reduced_motion = false
	high_contrast_hud = true
	combat_cues_enabled = true
	camera_shake_enabled = true
	camera_shake_scale = 1.0
	ui_scale_factor = 1.0
	caption_text_size = 16
	hud_mode = "always_on"
	hud_style = "rpg_hud"
	hud_opacity = 0.95
	show_minimap = true
	show_controls_legend = true
	show_crosshair = true
	show_performance_stats = false
	ui_scale = 1.0
	auto_pause_in_menu = true
	safe_chat_filter = true
	streamer_privacy_mode = false
	multiplayer_join_policy = "Room Code Only"
	creative_mode = false
	reset_vr_defaults(false)
	reset_controller_defaults()
	_save_dirty = true
	_save_debounce_timer = 0.1
	settings_changed.emit()

func reset_vr_defaults(emit_change: bool = true) -> void:
	vr_enabled = true
	vr_locomotion_mode = "smooth"
	vr_turn_mode = "snap"
	vr_snap_turn_angle = 45.0
	vr_comfort_vignette = true
	vr_seated_mode = false
	vr_height_offset = 0.0
	vr_world_scale = 1.0
	vr_hud_distance = 1.8
	if emit_change:
		_save_dirty = true
		_save_debounce_timer = 0.1
		settings_changed.emit()

func get_prompt_style() -> String:
	if pad_button_prompts != "Auto-Detect":
		return pad_button_prompts
	var pads := Input.get_connected_joypads()
	if pads.is_empty():
		return "Xbox"
	return ControllerConfig.detect_prompt_style(Input.get_joy_name(pads[0]))

func save_settings(path_override: String = "") -> void:
	_save_dirty = false
	var target_path := path_override if not path_override.is_empty() else SETTINGS_PATH
	var cfg := ConfigFile.new()
	cfg.set_value("controls", "mouse_sensitivity", mouse_sensitivity)
	cfg.set_value("controls", "mouse_ads_sensitivity", mouse_ads_sensitivity)
	cfg.set_value("controls", "mouse_smoothing", mouse_smoothing)
	cfg.set_value("controls", "controller_sensitivity", controller_sensitivity)
	cfg.set_value("controls", "invert_x", invert_x)
	cfg.set_value("controls", "invert_y", invert_y)
	cfg.set_value("controls", "camera_fov", camera_fov)
	cfg.set_value("controls", "camera_view", camera_view)
	cfg.set_value("controls", "camera_distance", camera_distance)
	cfg.set_value("controls", "camera_shoulder_offset", camera_shoulder_offset)
	cfg.set_value("controls", "camera_bob_strength", camera_bob_strength)
	cfg.set_value("controls", "keyboard_preset", keyboard_preset)
	cfg.set_value("controls", "shift_lock_enabled", shift_lock_enabled)
	cfg.set_value("controls", "tts_voices_enabled", tts_voices_enabled)
	cfg.set_value("video", "display_mode", display_mode)
	cfg.set_value("video", "vsync_mode", vsync_mode)
	cfg.set_value("video", "fps_cap_mode", fps_cap_mode)
	cfg.set_value("video", "render_scale", render_scale)
	cfg.set_value("video", "auto_render_scale", auto_render_scale)
	cfg.set_value("video", "gamma_brightness", gamma_brightness)
	cfg.set_value("video", "fog_enabled", fog_enabled)
	cfg.set_value("video", "render_distance", render_distance)
	cfg.set_value("video", "chunk_load_radius", chunk_load_radius)
	cfg.set_value("video", "particles_mode", particles_mode)
	cfg.set_value("video", "effects_mode", effects_mode)
	cfg.set_value("video", "power_mode", power_mode)
	cfg.set_value("video", "shadows_mode", shadows_mode)
	cfg.set_value("video", "toon_outline_mode", toon_outline_mode)
	cfg.set_value("video", "graphics_tier", graphics_tier)
	cfg.set_value("video", "aa_mode", aa_mode)
	cfg.set_value("video", "anisotropic_mode", anisotropic_mode)
	cfg.set_value("video", "ssao_hd_enabled", ssao_hd_enabled)
	cfg.set_value("audio", "master_volume", master_volume)
	cfg.set_value("audio", "music_volume", music_volume)
	cfg.set_value("audio", "sfx_volume", sfx_volume)
	cfg.set_value("audio", "voice_volume", voice_volume)
	cfg.set_value("audio", "ambient_whispers_enabled", ambient_whispers_enabled)
	cfg.set_value("audio", "ambient_npc_chatter_enabled", ambient_npc_chatter_enabled)
	cfg.set_value("audio", "ambient_volume", ambient_volume)
	cfg.set_value("audio", "voice_rate_scale", voice_rate_scale)
	cfg.set_value("audio", "player_voice_profile", player_voice_profile)
	cfg.set_value("audio", "custom_voice_pack", custom_voice_pack)
	cfg.set_value("audio", "player_voice_pitch", player_voice_pitch)
	cfg.set_value("audio", "prefer_real_human_voices", prefer_real_human_voices)
	cfg.set_value("audio", "subtitles_enabled", subtitles_enabled)
	cfg.set_value("audio", "reduced_motion", reduced_motion)
	cfg.set_value("accessibility", "high_contrast_hud", high_contrast_hud)
	cfg.set_value("accessibility", "combat_cues_enabled", combat_cues_enabled)
	cfg.set_value("accessibility", "camera_shake_enabled", camera_shake_enabled)
	cfg.set_value("accessibility", "camera_shake_scale", camera_shake_scale)
	cfg.set_value("accessibility", "ui_scale_factor", ui_scale_factor)
	cfg.set_value("accessibility", "caption_text_size", caption_text_size)
	cfg.set_value("accessibility", "subtitle_bg_opacity", subtitle_bg_opacity)
	cfg.set_value("accessibility", "directional_audio_captions", directional_audio_captions)
	cfg.set_value("accessibility", "colorblind_mode", colorblind_mode)
	cfg.set_value("privacy", "diagnostics_enabled", diagnostics_enabled)
	cfg.set_value("hud", "hud_mode", hud_mode)
	cfg.set_value("hud", "hud_style", hud_style)
	cfg.set_value("hud", "hud_opacity", hud_opacity)
	cfg.set_value("hud", "show_minimap", show_minimap)
	cfg.set_value("hud", "show_controls_legend", show_controls_legend)
	cfg.set_value("hud", "show_crosshair", show_crosshair)
	cfg.set_value("hud", "show_performance_stats", show_performance_stats)
	cfg.set_value("hud", "ui_scale", ui_scale)
	cfg.set_value("hud", "auto_pause_in_menu", auto_pause_in_menu)
	cfg.set_value("safety", "safe_chat_filter", safe_chat_filter)
	cfg.set_value("safety", "streamer_privacy_mode", streamer_privacy_mode)
	cfg.set_value("safety", "multiplayer_join_policy", multiplayer_join_policy)
	cfg.set_value("gameplay", "creative_mode", creative_mode)
	cfg.set_value("gameplay", "tutorial_completed", tutorial_completed)
	cfg.set_value("vr", "vr_enabled", vr_enabled)
	cfg.set_value("vr", "vr_locomotion_mode", vr_locomotion_mode)
	cfg.set_value("vr", "vr_turn_mode", vr_turn_mode)
	cfg.set_value("vr", "vr_snap_turn_angle", vr_snap_turn_angle)
	cfg.set_value("vr", "vr_comfort_vignette", vr_comfort_vignette)
	cfg.set_value("vr", "vr_seated_mode", vr_seated_mode)
	cfg.set_value("vr", "vr_height_offset", vr_height_offset)
	cfg.set_value("vr", "vr_world_scale", vr_world_scale)
	cfg.set_value("vr", "vr_hud_distance", vr_hud_distance)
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
	cfg.save(target_path)

func load_settings(path_override: String = "") -> void:
	var target_path := path_override if not path_override.is_empty() else SETTINGS_PATH
	var cfg := ConfigFile.new()
	if cfg.load(target_path) != OK:
		return
	mouse_sensitivity = clampf(float(cfg.get_value("controls", "mouse_sensitivity", 1.0)), 0.1, 3.0)
	mouse_ads_sensitivity = clampf(float(cfg.get_value("controls", "mouse_ads_sensitivity", 0.65)), 0.2, 1.5)
	mouse_smoothing = clampf(float(cfg.get_value("controls", "mouse_smoothing", 0.25)), 0.0, 0.85)
	controller_sensitivity = clampf(float(cfg.get_value("controls", "controller_sensitivity", 1.0)), 0.5, 4.0)
	invert_x = bool(cfg.get_value("controls", "invert_x", false))
	invert_y = bool(cfg.get_value("controls", "invert_y", false))
	camera_fov = clampf(float(cfg.get_value("controls", "camera_fov", 75.0)), 60.0, 110.0)
	camera_view = clampi(int(cfg.get_value("controls", "camera_view", 1)), 0, CAMERA_VIEWS.size() - 1)
	camera_distance = clampf(float(cfg.get_value("controls", "camera_distance", 4.6)), 2.4, 8.0)
	camera_shoulder_offset = clampf(float(cfg.get_value("controls", "camera_shoulder_offset", 0.55)), -1.1, 1.1)
	camera_bob_strength = clampf(float(cfg.get_value("controls", "camera_bob_strength", 1.0)), 0.0, 1.0)
	keyboard_preset = String(cfg.get_value("controls", "keyboard_preset", "default")).to_lower()
	if not KEYBOARD_PRESETS.has(keyboard_preset):
		keyboard_preset = "default"
	shift_lock_enabled = bool(cfg.get_value("controls", "shift_lock_enabled", true))
	tts_voices_enabled = bool(cfg.get_value("controls", "tts_voices_enabled", true))
	display_mode = String(cfg.get_value("video", "display_mode", "Windowed"))
	if not DISPLAY_MODES.has(display_mode):
		display_mode = "Windowed"
	vsync_mode = String(cfg.get_value("video", "vsync_mode", "On"))
	if not VSYNC_MODES.has(vsync_mode):
		vsync_mode = "On"
	fps_cap_mode = String(cfg.get_value("video", "fps_cap_mode", "60 FPS"))
	if not FPS_CAPS.has(fps_cap_mode):
		fps_cap_mode = "60 FPS"
	render_scale = clampf(float(cfg.get_value("video", "render_scale", 1.0)), 0.50, 1.0)
	auto_render_scale = bool(cfg.get_value("video", "auto_render_scale", true))
	gamma_brightness = clampf(float(cfg.get_value("video", "gamma_brightness", 1.0)), 0.70, 1.60)
	fog_enabled = bool(cfg.get_value("video", "fog_enabled", true))
	render_distance = clampf(float(cfg.get_value("video", "render_distance", 900.0)), 150.0, 1200.0)
	chunk_load_radius = clampi(int(cfg.get_value("video", "chunk_load_radius", 2)), 1, 6)
	particles_mode = String(cfg.get_value("video", "particles_mode", "All"))
	effects_mode = String(cfg.get_value("video", "effects_mode", "Balanced"))
	if not EFFECTS_MODES.has(effects_mode):
		effects_mode = "Balanced"
	power_mode = String(cfg.get_value("video", "power_mode", "Balanced"))
	shadows_mode = String(cfg.get_value("video", "shadows_mode", "High"))
	toon_outline_mode = String(cfg.get_value("video", "toon_outline_mode", "Auto"))
	if not TOON_OUTLINE_MODES.has(toon_outline_mode):
		toon_outline_mode = "Auto"
	graphics_tier = String(cfg.get_value("video", "graphics_tier", "balanced")).to_lower()
	if not GRAPHICS_TIERS.has(graphics_tier):
		graphics_tier = "balanced"
	aa_mode = String(cfg.get_value("video", "aa_mode", "Auto (Preset)"))
	if not AA_MODES.has(aa_mode):
		aa_mode = "Auto (Preset)"
	anisotropic_mode = String(cfg.get_value("video", "anisotropic_mode", "Auto (Preset)"))
	if not ANISO_MODES.has(anisotropic_mode):
		anisotropic_mode = "Auto (Preset)"
	ssao_hd_enabled = bool(cfg.get_value("video", "ssao_hd_enabled", true))
	master_volume = clampf(float(cfg.get_value("audio", "master_volume", 1.0)), 0.0, 1.0)
	music_volume = clampf(float(cfg.get_value("audio", "music_volume", 0.75)), 0.0, 1.0)
	sfx_volume = clampf(float(cfg.get_value("audio", "sfx_volume", 0.90)), 0.0, 1.0)
	voice_volume = clampf(float(cfg.get_value("audio", "voice_volume", 0.85)), 0.0, 1.0)
	ambient_whispers_enabled = bool(cfg.get_value("audio", "ambient_whispers_enabled", false))
	ambient_npc_chatter_enabled = bool(cfg.get_value("audio", "ambient_npc_chatter_enabled", false))
	ambient_volume = clampf(float(cfg.get_value("audio", "ambient_volume", 0.45)), 0.0, 1.0)
	voice_rate_scale = clampf(float(cfg.get_value("audio", "voice_rate_scale", 1.0)), 0.75, 1.35)
	player_voice_profile = String(cfg.get_value("audio", "player_voice_profile", "heroic_baritone"))
	if not PLAYER_VOICE_PROFILES.has(player_voice_profile):
		player_voice_profile = "heroic_baritone"
	custom_voice_pack = String(cfg.get_value("audio", "custom_voice_pack", ""))
	player_voice_pitch = clampf(float(cfg.get_value("audio", "player_voice_pitch", 1.0)), 0.80, 1.25)
	prefer_real_human_voices = bool(cfg.get_value("audio", "prefer_real_human_voices", true))
	subtitles_enabled = bool(cfg.get_value("audio", "subtitles_enabled", true))
	reduced_motion = bool(cfg.get_value("audio", "reduced_motion", false))
	high_contrast_hud = bool(cfg.get_value("accessibility", "high_contrast_hud", true))
	combat_cues_enabled = bool(cfg.get_value("accessibility", "combat_cues_enabled", true))
	camera_shake_enabled = bool(cfg.get_value("accessibility", "camera_shake_enabled", true))
	camera_shake_scale = clampf(float(cfg.get_value("accessibility", "camera_shake_scale", 1.0)), 0.0, 1.0)
	ui_scale_factor = clampf(float(cfg.get_value("accessibility", "ui_scale_factor", 1.0)), 0.85, 1.35)
	caption_text_size = clampi(int(cfg.get_value("accessibility", "caption_text_size", 16)), 14, 24)
	subtitle_bg_opacity = clampf(float(cfg.get_value("accessibility", "subtitle_bg_opacity", 0.78)), 0.35, 0.95)
	directional_audio_captions = bool(cfg.get_value("accessibility", "directional_audio_captions", true))
	colorblind_mode = String(cfg.get_value("accessibility", "colorblind_mode", "off")).to_lower()
	if not COLORBLIND_MODES.has(colorblind_mode):
		colorblind_mode = "off"
	diagnostics_enabled = bool(cfg.get_value("privacy", "diagnostics_enabled", false))
	hud_mode = String(cfg.get_value("hud", "hud_mode", "always_on")).to_lower()
	if not HUD_MODES.has(hud_mode):
		hud_mode = "always_on"
	hud_style = String(cfg.get_value("hud", "hud_style", "rpg_hud")).to_lower()
	if not HUD_STYLES.has(hud_style):
		hud_style = "rpg_hud"
	hud_opacity = clampf(float(cfg.get_value("hud", "hud_opacity", 0.95)), 0.40, 1.0)
	show_minimap = bool(cfg.get_value("hud", "show_minimap", true))
	show_controls_legend = bool(cfg.get_value("hud", "show_controls_legend", true))
	show_crosshair = bool(cfg.get_value("hud", "show_crosshair", true))
	show_performance_stats = bool(cfg.get_value("hud", "show_performance_stats", false))
	ui_scale = clampf(float(cfg.get_value("hud", "ui_scale", 1.0)), 0.85, 1.35)
	auto_pause_in_menu = bool(cfg.get_value("hud", "auto_pause_in_menu", true))
	safe_chat_filter = bool(cfg.get_value("safety", "safe_chat_filter", true))
	streamer_privacy_mode = bool(cfg.get_value("safety", "streamer_privacy_mode", false))
	multiplayer_join_policy = String(cfg.get_value("safety", "multiplayer_join_policy", "Room Code Only"))
	if not JOIN_POLICIES.has(multiplayer_join_policy):
		multiplayer_join_policy = "Room Code Only"
	creative_mode = bool(cfg.get_value("gameplay", "creative_mode", false))
	tutorial_completed = bool(cfg.get_value("gameplay", "tutorial_completed", false))
	vr_enabled = bool(cfg.get_value("vr", "vr_enabled", true))
	vr_locomotion_mode = String(cfg.get_value("vr", "vr_locomotion_mode", "smooth")).to_lower()
	if not VR_LOCOMOTION_MODES.has(vr_locomotion_mode):
		vr_locomotion_mode = "smooth"
	vr_turn_mode = String(cfg.get_value("vr", "vr_turn_mode", "snap")).to_lower()
	if not VR_TURN_MODES.has(vr_turn_mode):
		vr_turn_mode = "snap"
	var loaded_snap_deg: float = float(cfg.get_value("vr", "vr_snap_turn_angle", 45.0))
	if absf(loaded_snap_deg - 30.0) < 7.5:
		vr_snap_turn_angle = 30.0
	elif absf(loaded_snap_deg - 60.0) < 7.5:
		vr_snap_turn_angle = 60.0
	else:
		vr_snap_turn_angle = 45.0
	vr_comfort_vignette = bool(cfg.get_value("vr", "vr_comfort_vignette", true))
	vr_seated_mode = bool(cfg.get_value("vr", "vr_seated_mode", false))
	vr_height_offset = clampf(float(cfg.get_value("vr", "vr_height_offset", 0.0)), -0.5, 0.5)
	vr_world_scale = clampf(float(cfg.get_value("vr", "vr_world_scale", 1.0)), 0.85, 1.15)
	vr_hud_distance = clampf(float(cfg.get_value("vr", "vr_hud_distance", 1.8)), 1.2, 2.8)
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
