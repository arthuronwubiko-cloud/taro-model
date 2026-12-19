class_name HardwareScaler
extends Node

## Detects GPU & platform at boot and applies appropriate graphics presets
## (Compatibility/Mobile 60FPS on Intel Iris Plus / integrated GPUs,
##  or high visual fidelity on dedicated GPUs).

signal quality_profile_applied(profile_name: String, adapter_name: String)

var active_profile: String = "INTEGRATED_60FPS"
var adapter_name: String = "Unknown GPU"
var recommended_3d_scale: float = 1.0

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

func apply_auto_scaled_preset() -> Dictionary:
	adapter_name = RenderingServer.get_video_adapter_name()
	var is_integrated: bool = _is_integrated_gpu(adapter_name)
	var vp := get_viewport()
	recommended_3d_scale = compute_recommended_3d_scale(vp, 1 if is_integrated else 0)
	Engine.max_fps = 60
	if is_integrated:
		active_profile = "INTEGRATED_60FPS"
		if vp:
			vp.msaa_3d = Viewport.MSAA_DISABLED
			vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
			vp.scaling_3d_scale = recommended_3d_scale
	else:
		active_profile = "DEDICATED_HIGH"
		if vp:
			vp.msaa_3d = Viewport.MSAA_DISABLED if recommended_3d_scale < 0.99 else Viewport.MSAA_2X
			vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
			vp.scaling_3d_scale = recommended_3d_scale

	quality_profile_applied.emit(active_profile, adapter_name)
	return {"profile": active_profile, "adapter": adapter_name, "recommended_3d_scale": recommended_3d_scale}

func apply_environment_tuning(env: Environment) -> void:
	if env == null:
		return
	if active_profile == "DEDICATED_HIGH":
		env.glow_enabled = true
		env.glow_intensity = 0.55
		env.fog_enabled = true
		env.fog_density = 0.004
	else:
		env.glow_enabled = false
		env.glow_intensity = 0.0
		env.fog_enabled = true
		env.fog_density = 0.006
