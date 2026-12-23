class_name HardwareScaler
extends Node

## Detects GPU, renderer backend, and VR runtime at boot and applies AAA
## graphics presets across three tiers:
## - INTEGRATED_60FPS: GL Compatibility / 8 GB laptops (Intel Iris, Apple, mobile)
## - DEDICATED_FORWARD_PLUS: Dedicated desktop GPUs (Forward+ or High-Spec GL)
## - META_QUEST_VR: Standalone Meta Quest 2/3/3S (72/90 Hz, MSAA 2X, low post-FX)

signal quality_profile_applied(profile_name: String, adapter_name: String)

const PROFILE_INTEGRATED := "INTEGRATED_60FPS"
const PROFILE_DEDICATED := "DEDICATED_HIGH"
const PROFILE_FORWARD_PLUS := "DEDICATED_FORWARD_PLUS"
const PROFILE_META_QUEST := "META_QUEST_VR"

var active_profile: String = PROFILE_INTEGRATED
var adapter_name: String = "Unknown GPU"
var recommended_3d_scale: float = 1.0
var forward_plus_capable: bool = false


static func is_forward_plus_active() -> bool:
	var method: String = String(ProjectSettings.get_setting("rendering/renderer/rendering_method", "gl_compatibility"))
	return method == "forward_plus"


static func _is_meta_quest_device(adapter: String) -> bool:
	var lower_adapter: String = adapter.to_lower()
	var model: String = OS.get_model_name().to_lower()
	return (
		model.contains("quest")
		or model.contains("eureka")
		or model.contains("hollywood")
		or model.contains("panther")
		or (OS.has_feature("android") and lower_adapter.contains("adreno") and XRServer.find_interface("OpenXR") != null)
	)


static func _is_integrated_gpu(adapter: String) -> bool:
	var lower_adapter: String = adapter.to_lower()
	return (
		lower_adapter.contains("intel")
		or lower_adapter.contains("iris")
		or lower_adapter.contains("uhd")
		or lower_adapter.contains("vega")
		or lower_adapter.contains("apple")
		or OS.has_feature("mobile")
	)


static func compute_recommended_3d_scale(vp: Viewport = null, integrated_override: int = -1) -> float:
	var is_integrated: bool = _is_integrated_gpu(RenderingServer.get_video_adapter_name()) if integrated_override < 0 else (integrated_override > 0)
	var screen_scale: float = DisplayServer.screen_get_scale() if (DisplayServer.get_name() != "headless" and DisplayServer.get_screen_count() > 0) else 1.0
	var vp_size: Vector2 = Vector2.ZERO
	if vp != null:
		vp_size = Vector2(vp.get_visible_rect().size)
		if (vp_size.x <= 0.0 or vp_size.y <= 0.0) and vp is SubViewport:
			vp_size = Vector2((vp as SubViewport).size)
	if vp_size.x <= 0.0 or vp_size.y <= 0.0:
		if DisplayServer.get_name() != "headless":
			vp_size = Vector2(DisplayServer.window_get_size())
	if vp_size.x <= 0.0 or vp_size.y <= 0.0:
		vp_size = Vector2(1280.0, 720.0)
	var px: int = int(round(vp_size.x * vp_size.y))
	var is_hidpi: bool = screen_scale > 1.25 or px > 2_400_000
	if is_integrated:
		if is_hidpi:
			return clampf(sqrt(2_400_000.0 / float(maxi(1, px))), 0.58, 0.70)
		return 0.9 if OS.has_feature("mobile") else 1.0
	if px > 2_400_000:
		return clampf(sqrt(3_160_000.0 / float(maxi(1, px))), 0.58, 0.70)
	return 1.0


func _ready() -> void:
	apply_auto_scaled_preset()


func apply_profile_override(profile_name: String) -> Dictionary:
	var vp := get_viewport()
	forward_plus_capable = is_forward_plus_active()
	match profile_name:
		PROFILE_META_QUEST:
			active_profile = PROFILE_META_QUEST
			Engine.max_fps = 90
			recommended_3d_scale = 0.90
			if vp:
				vp.msaa_3d = Viewport.MSAA_2X
				vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
				vp.scaling_3d_scale = recommended_3d_scale
		PROFILE_FORWARD_PLUS:
			active_profile = PROFILE_FORWARD_PLUS
			Engine.max_fps = 120
			recommended_3d_scale = compute_recommended_3d_scale(vp, 0)
			if vp:
				vp.msaa_3d = Viewport.MSAA_2X
				vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR2 if forward_plus_capable else Viewport.SCALING_3D_MODE_BILINEAR
				vp.scaling_3d_scale = recommended_3d_scale
		PROFILE_DEDICATED:
			active_profile = PROFILE_DEDICATED
			Engine.max_fps = 60
			recommended_3d_scale = compute_recommended_3d_scale(vp, 0)
			if vp:
				vp.msaa_3d = Viewport.MSAA_DISABLED if recommended_3d_scale < 0.99 else Viewport.MSAA_2X
				vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
				vp.scaling_3d_scale = recommended_3d_scale
		_:
			active_profile = PROFILE_INTEGRATED
			Engine.max_fps = 60
			recommended_3d_scale = compute_recommended_3d_scale(vp, 1)
			if vp:
				vp.msaa_3d = Viewport.MSAA_DISABLED
				vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
				vp.scaling_3d_scale = recommended_3d_scale
	quality_profile_applied.emit(active_profile, adapter_name)
	return get_rendering_tier_summary()


func apply_auto_scaled_preset() -> Dictionary:
	adapter_name = RenderingServer.get_video_adapter_name()
	forward_plus_capable = is_forward_plus_active()
	if _is_meta_quest_device(adapter_name):
		return apply_profile_override(PROFILE_META_QUEST)
	if _is_integrated_gpu(adapter_name):
		return apply_profile_override(PROFILE_INTEGRATED)
	if forward_plus_capable:
		return apply_profile_override(PROFILE_FORWARD_PLUS)
	return apply_profile_override(PROFILE_DEDICATED)


func get_rendering_tier_summary() -> Dictionary:
	return {
		"profile": active_profile,
		"adapter": adapter_name,
		"recommended_3d_scale": recommended_3d_scale,
		"forward_plus_active": forward_plus_capable,
		"rendering_method": String(ProjectSettings.get_setting("rendering/renderer/rendering_method", "gl_compatibility")),
	}


func apply_environment_tuning(env: Environment) -> void:
	if env == null:
		return
	var is_fp: bool = is_forward_plus_active()
	if active_profile == PROFILE_META_QUEST:
		# Quest standalone: prioritize crisp 72/90Hz frame pacing over heavy screen-space FX.
		env.tonemap_mode = Environment.TONE_MAPPER_ACES
		env.glow_enabled = false
		env.glow_intensity = 0.0
		env.ssao_enabled = false
		env.fog_enabled = true
		env.fog_density = 0.0045
	elif active_profile in [PROFILE_FORWARD_PLUS, PROFILE_DEDICATED]:
		env.tonemap_mode = Environment.TONE_MAPPER_ACES
		env.glow_enabled = true
		env.glow_intensity = 0.55
		env.fog_enabled = true
		env.fog_density = 0.004
		if is_fp:
			env.ssao_enabled = true
			env.volumetric_fog_enabled = true
			env.volumetric_fog_density = 0.012
	else:
		env.glow_enabled = false
		env.glow_intensity = 0.0
		env.ssao_enabled = false
		env.fog_enabled = true
		env.fog_density = 0.006
