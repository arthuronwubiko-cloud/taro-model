class_name HardwareScaler
extends Node

## Detects GPU & platform at boot and applies appropriate graphics presets
## (Compatibility/Mobile 60FPS on Intel Iris Plus / integrated GPUs,
##  or high visual fidelity on dedicated GPUs).

signal quality_profile_applied(profile_name: String, adapter_name: String)

var active_profile: String = "INTEGRATED_60FPS"
var adapter_name: String = "Unknown GPU"

func _ready() -> void:
	apply_auto_scaled_preset()

func apply_auto_scaled_preset() -> Dictionary:
	adapter_name = RenderingServer.get_video_adapter_name()
	var lower_adapter := adapter_name.to_lower()
	var is_integrated := (
		lower_adapter.contains("intel")
		or lower_adapter.contains("iris")
		or lower_adapter.contains("uhd")
		or lower_adapter.contains("vega")
		or lower_adapter.contains("apple")
		or OS.has_feature("mobile")
	)

	var vp := get_viewport()
	if is_integrated:
		active_profile = "INTEGRATED_60FPS"
		Engine.max_fps = 60
		if vp:
			vp.msaa_3d = Viewport.MSAA_DISABLED
			vp.scaling_3d_scale = 0.9 if OS.has_feature("mobile") else 1.0
	else:
		active_profile = "DEDICATED_HIGH"
		Engine.max_fps = 120
		if vp:
			vp.msaa_3d = Viewport.MSAA_2X
			vp.scaling_3d_scale = 1.0

	quality_profile_applied.emit(active_profile, adapter_name)
	return {"profile": active_profile, "adapter": adapter_name}

func apply_environment_tuning(env: Environment) -> void:
	if env == null:
		return
	if active_profile == "DEDICATED_HIGH":
		env.glow_enabled = true
		env.glow_intensity = 0.55
		env.fog_enabled = true
		env.fog_density = 0.004
	else:
		env.glow_enabled = true
		env.glow_intensity = 0.35
		env.fog_enabled = true
		env.fog_density = 0.006
