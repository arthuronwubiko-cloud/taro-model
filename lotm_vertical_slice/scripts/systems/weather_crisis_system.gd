class_name WeatherCrisisSystem
extends Node

## Dynamic Weather & Weather Crisis System (Legends of the Taros: The Day Has Come):
## - Normal States: CLEAR, OVERCAST, RAIN, WIND_GALE, SNOW
## - Crisis States (Cataclysms): BLOOD_TEMPEST, ASH_BLIZZARD, ASTRAL_MAELSTROM
## - Biome-weighted natural transitions across all 11 biomes
## - Exposes atmosphere modifiers, wind vectors, chill/resonance multipliers, and SaveManager serialization

signal weather_changed(prev_state: String, new_state: String, is_crisis: bool)
signal crisis_alert(msg: String)

const STATE_CLEAR := "CLEAR"
const STATE_OVERCAST := "OVERCAST"
const STATE_RAIN := "RAIN"
const STATE_WIND_GALE := "WIND_GALE"
const STATE_SNOW := "SNOW"
const STATE_BLOOD_TEMPEST := "BLOOD_TEMPEST"
const STATE_ASH_BLIZZARD := "ASH_BLIZZARD"
const STATE_ASTRAL_MAELSTROM := "ASTRAL_MAELSTROM"

const NORMAL_STATES: Array[String] = [
	STATE_CLEAR,
	STATE_OVERCAST,
	STATE_RAIN,
	STATE_WIND_GALE,
	STATE_SNOW
]

const CRISIS_STATES: Array[String] = [
	STATE_BLOOD_TEMPEST,
	STATE_ASH_BLIZZARD,
	STATE_ASTRAL_MAELSTROM
]

const ALL_STATES: Array[String] = [
	STATE_CLEAR,
	STATE_OVERCAST,
	STATE_RAIN,
	STATE_WIND_GALE,
	STATE_SNOW,
	STATE_BLOOD_TEMPEST,
	STATE_ASH_BLIZZARD,
	STATE_ASTRAL_MAELSTROM
]

const STATE_PROFILES := {
	STATE_CLEAR: {
		"label": "Clear Skies",
		"is_crisis": false,
		"badge_color": Color(0.918, 0.878, 0.800),
		"sky_top_tint": Color(0.16, 0.26, 0.44),
		"sky_horizon_tint": Color(0.68, 0.58, 0.48),
		"sky_blend": 0.0,
		"fog_color": Color(0.58, 0.62, 0.68),
		"fog_blend": 0.0,
		"fog_density_mult": 1.0,
		"sun_energy_mult": 1.0,
		"sun_color_tint": Color(1.0, 0.94, 0.82),
		"sun_tint_blend": 0.0,
		"wetness_target": 0.0,
		"snow_target": 0.0,
		"wind_speed": 1.5,
		"precip_kind": "none",
		"precip_intensity": 0.0,
		"lightning_interval_min": 0.0,
		"lightning_interval_max": 0.0,
		"lightning_color": Color(0.85, 0.92, 1.0),
		"stamina_chill_mult": 1.0,
		"spirit_regen_mult": 1.0,
		"default_duration_sec": 180.0
	},
	STATE_OVERCAST: {
		"label": "Overcast Mist",
		"is_crisis": false,
		"badge_color": Color(0.722, 0.682, 0.600),
		"sky_top_tint": Color(0.18, 0.21, 0.27),
		"sky_horizon_tint": Color(0.42, 0.44, 0.49),
		"sky_blend": 0.58,
		"fog_color": Color(0.38, 0.41, 0.47),
		"fog_blend": 0.55,
		"fog_density_mult": 1.45,
		"sun_energy_mult": 0.72,
		"sun_color_tint": Color(0.76, 0.80, 0.88),
		"sun_tint_blend": 0.38,
		"wetness_target": 0.15,
		"snow_target": 0.0,
		"wind_speed": 3.2,
		"precip_kind": "none",
		"precip_intensity": 0.0,
		"lightning_interval_min": 0.0,
		"lightning_interval_max": 0.0,
		"lightning_color": Color(0.80, 0.88, 1.0),
		"stamina_chill_mult": 1.0,
		"spirit_regen_mult": 1.0,
		"default_duration_sec": 180.0
	},
	STATE_RAIN: {
		"label": "Ironfall Rain",
		"is_crisis": false,
		"badge_color": Color(0.42, 0.76, 0.94),
		"sky_top_tint": Color(0.10, 0.14, 0.22),
		"sky_horizon_tint": Color(0.28, 0.34, 0.42),
		"sky_blend": 0.78,
		"fog_color": Color(0.26, 0.32, 0.40),
		"fog_blend": 0.72,
		"fog_density_mult": 1.85,
		"sun_energy_mult": 0.55,
		"sun_color_tint": Color(0.64, 0.74, 0.90),
		"sun_tint_blend": 0.55,
		"wetness_target": 0.92,
		"snow_target": 0.0,
		"wind_speed": 6.5,
		"precip_kind": "rain",
		"precip_intensity": 0.75,
		"lightning_interval_min": 14.0,
		"lightning_interval_max": 28.0,
		"lightning_color": Color(0.82, 0.90, 1.0),
		"stamina_chill_mult": 1.0,
		"spirit_regen_mult": 1.0,
		"default_duration_sec": 180.0
	},
	STATE_WIND_GALE: {
		"label": "Highland Gale",
		"is_crisis": false,
		"badge_color": Color(0.784, 0.608, 0.235),
		"sky_top_tint": Color(0.18, 0.24, 0.34),
		"sky_horizon_tint": Color(0.56, 0.52, 0.44),
		"sky_blend": 0.42,
		"fog_color": Color(0.48, 0.48, 0.46),
		"fog_blend": 0.40,
		"fog_density_mult": 1.40,
		"sun_energy_mult": 0.86,
		"sun_color_tint": Color(0.95, 0.88, 0.72),
		"sun_tint_blend": 0.25,
		"wetness_target": 0.05,
		"snow_target": 0.0,
		"wind_speed": 14.5,
		"precip_kind": "wind",
		"precip_intensity": 0.65,
		"lightning_interval_min": 0.0,
		"lightning_interval_max": 0.0,
		"lightning_color": Color(0.88, 0.92, 1.0),
		"stamina_chill_mult": 1.0,
		"spirit_regen_mult": 1.0,
		"default_duration_sec": 180.0
	},
	STATE_SNOW: {
		"label": "Frostfall Snow",
		"is_crisis": false,
		"badge_color": Color(0.78, 0.92, 1.0),
		"sky_top_tint": Color(0.24, 0.30, 0.40),
		"sky_horizon_tint": Color(0.68, 0.74, 0.82),
		"sky_blend": 0.72,
		"fog_color": Color(0.64, 0.70, 0.78),
		"fog_blend": 0.68,
		"fog_density_mult": 1.95,
		"sun_energy_mult": 0.68,
		"sun_color_tint": Color(0.84, 0.91, 1.0),
		"sun_tint_blend": 0.48,
		"wetness_target": 0.18,
		"snow_target": 0.85,
		"wind_speed": 5.0,
		"precip_kind": "snow",
		"precip_intensity": 0.72,
		"lightning_interval_min": 0.0,
		"lightning_interval_max": 0.0,
		"lightning_color": Color(0.85, 0.92, 1.0),
		"stamina_chill_mult": 0.72,
		"spirit_regen_mult": 1.0,
		"default_duration_sec": 180.0
	},
	STATE_BLOOD_TEMPEST: {
		"label": "CRISIS: Blood Tempest",
		"is_crisis": true,
		"badge_color": Color(0.86, 0.24, 0.32),
		"sky_top_tint": Color(0.16, 0.05, 0.08),
		"sky_horizon_tint": Color(0.545, 0.149, 0.208),
		"sky_blend": 0.88,
		"fog_color": Color(0.42, 0.14, 0.18),
		"fog_blend": 0.82,
		"fog_density_mult": 2.35,
		"sun_energy_mult": 0.42,
		"sun_color_tint": Color(0.92, 0.34, 0.38),
		"sun_tint_blend": 0.70,
		"wetness_target": 1.0,
		"snow_target": 0.0,
		"wind_speed": 17.0,
		"precip_kind": "blood_rain",
		"precip_intensity": 1.0,
		"lightning_interval_min": 5.0,
		"lightning_interval_max": 11.0,
		"lightning_color": Color(0.95, 0.26, 0.34),
		"stamina_chill_mult": 1.0,
		"spirit_regen_mult": 1.0,
		"default_duration_sec": 135.0
	},
	STATE_ASH_BLIZZARD: {
		"label": "CRISIS: Ash Blizzard",
		"is_crisis": true,
		"badge_color": Color(0.92, 0.56, 0.28),
		"sky_top_tint": Color(0.14, 0.12, 0.14),
		"sky_horizon_tint": Color(0.46, 0.36, 0.32),
		"sky_blend": 0.90,
		"fog_color": Color(0.36, 0.33, 0.34),
		"fog_blend": 0.86,
		"fog_density_mult": 2.65,
		"sun_energy_mult": 0.45,
		"sun_color_tint": Color(0.88, 0.62, 0.44),
		"sun_tint_blend": 0.62,
		"wetness_target": 0.15,
		"snow_target": 0.72,
		"wind_speed": 13.5,
		"precip_kind": "ash",
		"precip_intensity": 1.0,
		"lightning_interval_min": 10.0,
		"lightning_interval_max": 18.0,
		"lightning_color": Color(0.98, 0.58, 0.24),
		"stamina_chill_mult": 0.58,
		"spirit_regen_mult": 1.0,
		"default_duration_sec": 135.0
	},
	STATE_ASTRAL_MAELSTROM: {
		"label": "CRISIS: Astral Maelstrom",
		"is_crisis": true,
		"badge_color": Color(0.620, 0.400, 0.980),
		"sky_top_tint": Color(0.10, 0.08, 0.22),
		"sky_horizon_tint": Color(0.46, 0.30, 0.72),
		"sky_blend": 0.86,
		"fog_color": Color(0.30, 0.22, 0.48),
		"fog_blend": 0.78,
		"fog_density_mult": 2.10,
		"sun_energy_mult": 0.58,
		"sun_color_tint": Color(0.74, 0.62, 1.0),
		"sun_tint_blend": 0.65,
		"wetness_target": 0.40,
		"snow_target": 0.12,
		"wind_speed": 12.0,
		"precip_kind": "astral",
		"precip_intensity": 0.95,
		"lightning_interval_min": 6.0,
		"lightning_interval_max": 13.0,
		"lightning_color": Color(0.620, 0.400, 0.980),
		"stamina_chill_mult": 1.0,
		"spirit_regen_mult": 1.15,
		"default_duration_sec": 135.0
	}
}

const BIOME_WEATHER_WEIGHTS := {
	"Sunscorch Desert": {"CLEAR": 52.0, "WIND_GALE": 28.0, "OVERCAST": 12.0, "RAIN": 4.0, "SNOW": 0.0},
	"Frostpeak Tundra": {"SNOW": 48.0, "OVERCAST": 22.0, "WIND_GALE": 18.0, "CLEAR": 12.0, "RAIN": 0.0},
	"Obsidian Ashlands": {"OVERCAST": 34.0, "WIND_GALE": 26.0, "SNOW": 18.0, "CLEAR": 12.0, "RAIN": 10.0},
	"Azure Coast & Sea": {"CLEAR": 30.0, "RAIN": 30.0, "WIND_GALE": 24.0, "OVERCAST": 16.0, "SNOW": 0.0},
	"Ironspire Metropolis": {"OVERCAST": 34.0, "RAIN": 28.0, "CLEAR": 24.0, "WIND_GALE": 10.0, "SNOW": 4.0},
	"Verdant Heartlands": {"CLEAR": 42.0, "OVERCAST": 24.0, "RAIN": 22.0, "WIND_GALE": 10.0, "SNOW": 2.0},
	"Mirrorlake Marshes": {"OVERCAST": 36.0, "RAIN": 34.0, "CLEAR": 18.0, "WIND_GALE": 10.0, "SNOW": 2.0},
	"Crimson Canyons": {"CLEAR": 40.0, "WIND_GALE": 30.0, "OVERCAST": 18.0, "RAIN": 10.0, "SNOW": 2.0},
	"Skyreach Peaks": {"WIND_GALE": 36.0, "SNOW": 30.0, "OVERCAST": 20.0, "CLEAR": 14.0, "RAIN": 0.0},
	"Starfall Plateau": {"CLEAR": 28.0, "OVERCAST": 26.0, "WIND_GALE": 24.0, "SNOW": 14.0, "RAIN": 8.0},
	"Emerald Whisperwoods": {"OVERCAST": 32.0, "RAIN": 30.0, "CLEAR": 26.0, "WIND_GALE": 10.0, "SNOW": 2.0}
}

const BIOME_CRISIS_WEIGHTS := {
	"Sunscorch Desert": {"BLOOD_TEMPEST": 45.0, "ASH_BLIZZARD": 35.0, "ASTRAL_MAELSTROM": 20.0},
	"Frostpeak Tundra": {"ASH_BLIZZARD": 60.0, "ASTRAL_MAELSTROM": 25.0, "BLOOD_TEMPEST": 15.0},
	"Obsidian Ashlands": {"ASH_BLIZZARD": 55.0, "BLOOD_TEMPEST": 30.0, "ASTRAL_MAELSTROM": 15.0},
	"Azure Coast & Sea": {"BLOOD_TEMPEST": 50.0, "ASTRAL_MAELSTROM": 35.0, "ASH_BLIZZARD": 15.0},
	"Ironspire Metropolis": {"BLOOD_TEMPEST": 34.0, "ASH_BLIZZARD": 33.0, "ASTRAL_MAELSTROM": 33.0},
	"Verdant Heartlands": {"BLOOD_TEMPEST": 36.0, "ASTRAL_MAELSTROM": 34.0, "ASH_BLIZZARD": 30.0},
	"Mirrorlake Marshes": {"BLOOD_TEMPEST": 45.0, "ASTRAL_MAELSTROM": 35.0, "ASH_BLIZZARD": 20.0},
	"Crimson Canyons": {"BLOOD_TEMPEST": 55.0, "ASH_BLIZZARD": 30.0, "ASTRAL_MAELSTROM": 15.0},
	"Skyreach Peaks": {"ASH_BLIZZARD": 45.0, "ASTRAL_MAELSTROM": 40.0, "BLOOD_TEMPEST": 15.0},
	"Starfall Plateau": {"ASTRAL_MAELSTROM": 65.0, "BLOOD_TEMPEST": 20.0, "ASH_BLIZZARD": 15.0},
	"Emerald Whisperwoods": {"ASTRAL_MAELSTROM": 45.0, "BLOOD_TEMPEST": 35.0, "ASH_BLIZZARD": 20.0}
}

const CRISIS_TRIGGER_CHANCE := 0.12
const CRISIS_MIN_COOLDOWN_SEC := 240.0

var world_manager: WorldManager = null
var player: PlayerController = null
var optimizer: LowSpecMemoryAndHDDOptimizer = null
var settings_system: SettingsSystem = null

var current_state: String = STATE_CLEAR
var current_biome: String = "Ironspire Metropolis"
var state_duration_sec: float = 180.0
var state_time_remaining: float = 180.0
var wind_azimuth_rad: float = 0.65
var surface_wetness: float = 0.0
var surface_snow_cover: float = 0.0
var lightning_flash_intensity: float = 0.0

var _elapsed_time: float = 0.0
var _time_since_last_crisis: float = CRISIS_MIN_COOLDOWN_SEC
var _lightning_timer: float = 0.0
var _last_applied_wetness: float = -1.0
var _last_applied_snow: float = -1.0

var _cur_wind_speed: float = 1.5
var _cur_sky_top_tint: Color = Color(0.16, 0.26, 0.44)
var _cur_sky_horizon_tint: Color = Color(0.68, 0.58, 0.48)
var _cur_sky_blend: float = 0.0
var _cur_fog_color: Color = Color(0.58, 0.62, 0.68)
var _cur_fog_blend: float = 0.0
var _cur_fog_density_mult: float = 1.0
var _cur_sun_energy_mult: float = 1.0
var _cur_sun_color_tint: Color = Color(1.0, 0.94, 0.82)
var _cur_sun_tint_blend: float = 0.0
var _cur_lightning_color: Color = Color(0.85, 0.92, 1.0)
var _rng := RandomNumberGenerator.new()

func _ready() -> void:
	_rng.randomize()

func setup(
	wld: WorldManager = null,
	ply: PlayerController = null,
	opt: LowSpecMemoryAndHDDOptimizer = null,
	set_sys: SettingsSystem = null
) -> void:
	world_manager = wld
	player = ply
	optimizer = opt
	settings_system = set_sys
	_rng.randomize()
	if world_manager != null and player != null:
		var pos: Vector3 = player.global_position if player.is_inside_tree() else player.position
		current_biome = world_manager.get_biome_at(pos.x, pos.z)
	set_weather(STATE_CLEAR, 180.0, true)

func _process(delta: float) -> void:
	step(delta)

func step(delta: float) -> void:
	var dt: float = maxf(delta, 0.0)
	if dt <= 0.0:
		return
	if world_manager != null and world_manager.is_paused:
		return

	_elapsed_time += dt
	if world_manager != null and player != null:
		var pos: Vector3 = player.global_position if player.is_inside_tree() else player.position
		current_biome = world_manager.get_biome_at(pos.x, pos.z)

	var prof: Dictionary = get_state_profile(current_state)
	var target_wet: float = clampf(float(prof.get("wetness_target", 0.0)), 0.0, 1.0)
	var target_snow: float = clampf(float(prof.get("snow_target", 0.0)), 0.0, 1.0)
	var wet_rate: float = 0.09 if target_wet > surface_wetness else 0.04
	var snow_rate: float = 0.07 if target_snow > surface_snow_cover else 0.035
	surface_wetness = move_toward(surface_wetness, target_wet, wet_rate * dt)
	surface_snow_cover = move_toward(surface_snow_cover, target_snow, snow_rate * dt)
	_push_surface_state_to_world(false)

	var atmos_rate: float = clampf(dt * 0.85, 0.0, 1.0)
	_cur_wind_speed = lerpf(_cur_wind_speed, float(prof.get("wind_speed", 1.5)), atmos_rate)
	_cur_sky_top_tint = _cur_sky_top_tint.lerp(prof.get("sky_top_tint", Color(0.16, 0.26, 0.44)) as Color, atmos_rate)
	_cur_sky_horizon_tint = _cur_sky_horizon_tint.lerp(prof.get("sky_horizon_tint", Color(0.68, 0.58, 0.48)) as Color, atmos_rate)
	_cur_sky_blend = lerpf(_cur_sky_blend, float(prof.get("sky_blend", 0.0)), atmos_rate)
	_cur_fog_color = _cur_fog_color.lerp(prof.get("fog_color", Color(0.58, 0.62, 0.68)) as Color, atmos_rate)
	_cur_fog_blend = lerpf(_cur_fog_blend, float(prof.get("fog_blend", 0.0)), atmos_rate)
	_cur_fog_density_mult = lerpf(_cur_fog_density_mult, float(prof.get("fog_density_mult", 1.0)), atmos_rate)
	_cur_sun_energy_mult = lerpf(_cur_sun_energy_mult, float(prof.get("sun_energy_mult", 1.0)), atmos_rate)
	_cur_sun_color_tint = _cur_sun_color_tint.lerp(prof.get("sun_color_tint", Color(1.0, 0.94, 0.82)) as Color, atmos_rate)
	_cur_sun_tint_blend = lerpf(_cur_sun_tint_blend, float(prof.get("sun_tint_blend", 0.0)), atmos_rate)
	_cur_lightning_color = _cur_lightning_color.lerp(prof.get("lightning_color", Color(0.85, 0.92, 1.0)) as Color, atmos_rate)

	var reduced_motion_on: bool = settings_system != null and settings_system.reduced_motion
	if not reduced_motion_on:
		wind_azimuth_rad = wrapf(wind_azimuth_rad + sin(_elapsed_time * 0.05) * 0.08 * dt, -PI, PI)

	if reduced_motion_on:
		lightning_flash_intensity = 0.0
	else:
		lightning_flash_intensity = maxf(0.0, lightning_flash_intensity - dt * 3.8)
		var l_min: float = float(prof.get("lightning_interval_min", 0.0))
		var l_max: float = float(prof.get("lightning_interval_max", 0.0))
		if l_max > 0.0 and l_min > 0.0:
			_lightning_timer -= dt
			if _lightning_timer <= 0.0:
				trigger_lightning_flash(_rng.randf_range(0.65, 1.0))
				_lightning_timer = _rng.randf_range(l_min, l_max)

	var gameplay_paused: bool = player != null and player.ui_blocking_input
	if not gameplay_paused:
		state_time_remaining -= dt
		if not is_crisis_active():
			_time_since_last_crisis += dt
		if state_time_remaining <= 0.0:
			_transition_next_biome_weather()

func _transition_next_biome_weather() -> void:
	var was_crisis: bool = is_crisis_active()
	var allow_crisis: bool = (not was_crisis) and (_time_since_last_crisis >= CRISIS_MIN_COOLDOWN_SEC) and (_rng.randf() < CRISIS_TRIGGER_CHANCE)
	var next_state: String = ""
	var dur: float = 180.0
	if allow_crisis:
		next_state = pick_biome_weighted_crisis(current_biome)
		dur = float(get_state_profile(next_state).get("default_duration_sec", 135.0))
	else:
		next_state = pick_biome_weighted_state(current_biome, false, current_state)
		dur = _rng.randf_range(150.0, 220.0)
	_apply_state_transition(next_state, dur, false)

func _resolve_state_token(state_name: String) -> String:
	var tok: String = state_name.strip_edges().to_upper().replace("-", "_").replace(" ", "_")
	match tok:
		"CLEAR", "SUNNY", "NONE":
			return STATE_CLEAR
		"OVERCAST", "CLOUDY", "CLOUDS", "MIST":
			return STATE_OVERCAST
		"RAIN", "STORM", "RAINSTORM":
			return STATE_RAIN
		"WIND", "GALE", "WIND_GALE", "HIGHLAND_GALE":
			return STATE_WIND_GALE
		"SNOW", "FLURRY", "FROST":
			return STATE_SNOW
		"BLOOD_TEMPEST", "BLOOD", "TEMPEST":
			return STATE_BLOOD_TEMPEST
		"ASH_BLIZZARD", "ASH", "BLIZZARD":
			return STATE_ASH_BLIZZARD
		"ASTRAL_MAELSTROM", "ASTRAL", "MAELSTROM":
			return STATE_ASTRAL_MAELSTROM
		"CRISIS":
			return pick_biome_weighted_crisis(current_biome)
		_:
			return ""

func set_weather(state_name: String, duration_sec: float = 180.0, instant: bool = true) -> Dictionary:
	var resolved: String = _resolve_state_token(state_name)
	if resolved.is_empty():
		return {
			"ok": false,
			"state": current_state,
			"message": "Unknown weather state '%s'. Options: clear, overcast, rain, wind, snow, blood_tempest, ash_blizzard, astral_maelstrom, crisis" % state_name
		}
	return _apply_state_transition(resolved, duration_sec, instant)

func trigger_crisis(duration_sec: float = 135.0) -> Dictionary:
	var chosen: String = pick_biome_weighted_crisis(current_biome)
	return _apply_state_transition(chosen, duration_sec, true)

func _apply_state_transition(new_state: String, duration_sec: float, instant_atmosphere: bool) -> Dictionary:
	var prev: String = current_state
	current_state = new_state
	var prof: Dictionary = get_state_profile(current_state)
	var eff_dur: float = maxf(10.0, duration_sec) if duration_sec > 0.0 else float(prof.get("default_duration_sec", 180.0))
	state_duration_sec = eff_dur
	state_time_remaining = eff_dur

	# Update wind speed immediately so wind queries respond on the first frame
	_cur_wind_speed = float(prof.get("wind_speed", 1.5))

	var l_min: float = float(prof.get("lightning_interval_min", 0.0))
	var l_max: float = float(prof.get("lightning_interval_max", 0.0))
	if l_max > 0.0 and l_min > 0.0:
		_lightning_timer = _rng.randf_range(l_min * 0.35, l_max * 0.7)
	else:
		_lightning_timer = 0.0
		lightning_flash_intensity = 0.0

	if instant_atmosphere:
		_cur_sky_top_tint = prof.get("sky_top_tint", Color(0.16, 0.26, 0.44)) as Color
		_cur_sky_horizon_tint = prof.get("sky_horizon_tint", Color(0.68, 0.58, 0.48)) as Color
		_cur_sky_blend = float(prof.get("sky_blend", 0.0))
		_cur_fog_color = prof.get("fog_color", Color(0.58, 0.62, 0.68)) as Color
		_cur_fog_blend = float(prof.get("fog_blend", 0.0))
		_cur_fog_density_mult = float(prof.get("fog_density_mult", 1.0))
		_cur_sun_energy_mult = float(prof.get("sun_energy_mult", 1.0))
		_cur_sun_color_tint = prof.get("sun_color_tint", Color(1.0, 0.94, 0.82)) as Color
		_cur_sun_tint_blend = float(prof.get("sun_tint_blend", 0.0))
		_cur_lightning_color = prof.get("lightning_color", Color(0.85, 0.92, 1.0)) as Color
		surface_wetness = clampf(float(prof.get("wetness_target", 0.0)), 0.0, 1.0)
		surface_snow_cover = clampf(float(prof.get("snow_target", 0.0)), 0.0, 1.0)
		_push_surface_state_to_world(true)

	if world_manager != null and world_manager.has_method("refresh_weather_visuals"):
		world_manager.refresh_weather_visuals()

	var is_crisis: bool = bool(prof.get("is_crisis", false))
	if is_crisis:
		_time_since_last_crisis = 0.0
		crisis_alert.emit(_build_crisis_alert_message(current_state, current_biome))

	weather_changed.emit(prev, current_state, is_crisis)
	return {
		"ok": true,
		"prev_state": prev,
		"state": current_state,
		"label": String(prof.get("label", current_state)),
		"is_crisis": is_crisis,
		"duration_sec": eff_dur,
		"message": "Weather set to [%s] in %s (%.0fs)." % [String(prof.get("label", current_state)), current_biome, eff_dur]
	}

func _build_crisis_alert_message(state_name: String, biome_name: String) -> String:
	match state_name:
		STATE_BLOOD_TEMPEST:
			return "WEATHER CRISIS [BLOOD TEMPEST] in %s! Crimson gale-force rains and lightning lash the horizon." % biome_name
		STATE_ASH_BLIZZARD:
			return "WEATHER CRISIS [ASH BLIZZARD] in %s! Freezing cinder-squalls chill stamina recovery (light Torch [T] or Armament Aura [H])." % biome_name
		STATE_ASTRAL_MAELSTROM:
			return "WEATHER CRISIS [ASTRAL MAELSTROM] in %s! Starlight vortices surge (+15%% passive Spirituality regen resonance)." % biome_name
		_:
			return "WEATHER ALERT [%s] in %s!" % [state_name, biome_name]

func _push_surface_state_to_world(force: bool = false) -> void:
	if world_manager == null:
		return
	if force or absf(surface_wetness - _last_applied_wetness) > 0.008 or absf(surface_snow_cover - _last_applied_snow) > 0.008:
		_last_applied_wetness = surface_wetness
		_last_applied_snow = surface_snow_cover
		world_manager.apply_weather_surface_state(surface_wetness, surface_snow_cover)

func trigger_lightning_flash(strength: float = 1.0) -> void:
	if settings_system != null and settings_system.reduced_motion:
		lightning_flash_intensity = 0.0
		return
	lightning_flash_intensity = clampf(maxf(lightning_flash_intensity, strength), 0.0, 1.0)

func pick_biome_weighted_state(biome_name: String, allow_crisis: bool = false, exclude_state: String = "") -> String:
	if allow_crisis:
		return pick_biome_weighted_crisis(biome_name)
	var weights: Dictionary = BIOME_WEATHER_WEIGHTS.get(biome_name, BIOME_WEATHER_WEIGHTS["Ironspire Metropolis"]) as Dictionary
	var candidates: Array[String] = []
	var weight_vals: Array[float] = []
	var total: float = 0.0
	for s_name in NORMAL_STATES:
		var w: float = float(weights.get(s_name, 10.0))
		if s_name == exclude_state:
			w *= 0.20
		if w > 0.0:
			candidates.append(s_name)
			weight_vals.append(w)
			total += w
	if candidates.is_empty() or total <= 0.0:
		return STATE_CLEAR
	var roll: float = _rng.randf() * total
	var accum: float = 0.0
	for i in range(candidates.size()):
		accum += weight_vals[i]
		if roll <= accum:
			return candidates[i]
	return candidates[candidates.size() - 1]

func pick_biome_weighted_crisis(biome_name: String) -> String:
	var weights: Dictionary = BIOME_CRISIS_WEIGHTS.get(biome_name, BIOME_CRISIS_WEIGHTS["Ironspire Metropolis"]) as Dictionary
	var total: float = 0.0
	var weight_vals: Array[float] = []
	for c_name in CRISIS_STATES:
		var w: float = maxf(0.0, float(weights.get(c_name, 10.0)))
		weight_vals.append(w)
		total += w
	if total <= 0.0:
		return STATE_BLOOD_TEMPEST
	var roll: float = _rng.randf() * total
	var accum: float = 0.0
	for i in range(CRISIS_STATES.size()):
		accum += weight_vals[i]
		if roll <= accum:
			return CRISIS_STATES[i]
	return CRISIS_STATES[CRISIS_STATES.size() - 1]

func get_state_profile(state_name: String = "") -> Dictionary:
	var key: String = current_state if state_name.is_empty() else state_name
	return STATE_PROFILES.get(key, STATE_PROFILES[STATE_CLEAR]) as Dictionary

func get_current_state() -> String:
	return current_state

func is_crisis_active() -> bool:
	var prof: Dictionary = get_state_profile(current_state)
	return bool(prof.get("is_crisis", false))

func get_wind_vector() -> Vector3:
	var base_dir := Vector3(cos(wind_azimuth_rad), 0.0, sin(wind_azimuth_rad)).normalized()
	var reduced_motion_on: bool = settings_system != null and settings_system.reduced_motion
	var gust: float = 1.0 if reduced_motion_on else (1.0 + 0.16 * sin(_elapsed_time * 1.15) + 0.07 * cos(_elapsed_time * 2.7))
	return base_dir * maxf(0.0, _cur_wind_speed * gust)

func get_wind_drift_vector(is_airborne: bool = false, is_gliding: bool = false) -> Vector3:
	if not is_airborne and not is_gliding:
		return Vector3.ZERO
	if current_state != STATE_WIND_GALE and not is_crisis_active():
		return Vector3.ZERO
	var wind: Vector3 = get_wind_vector()
	var scale: float = 0.18 if is_gliding else 0.10
	if settings_system != null and settings_system.reduced_motion:
		scale *= 0.45
	return Vector3(wind.x * scale, 0.0, wind.z * scale)

func get_stamina_recovery_multiplier(torch_enabled: bool = false, armament_active: bool = false) -> float:
	var prof: Dictionary = get_state_profile(current_state)
	var base_chill: float = float(prof.get("stamina_chill_mult", 1.0))
	if base_chill >= 0.999:
		return 1.0
	if torch_enabled and armament_active:
		return 1.0
	if torch_enabled or armament_active:
		return lerpf(base_chill, 1.0, 0.80)
	return base_chill

func get_spirit_regen_multiplier() -> float:
	var prof: Dictionary = get_state_profile(current_state)
	return float(prof.get("spirit_regen_mult", 1.0))

func get_atmosphere_state() -> Dictionary:
	var prof: Dictionary = get_state_profile(current_state)
	var reduced_motion_on: bool = settings_system != null and settings_system.reduced_motion
	return {
		"state": current_state,
		"is_crisis": bool(prof.get("is_crisis", false)),
		"sky_top_tint": _cur_sky_top_tint,
		"sky_horizon_tint": _cur_sky_horizon_tint,
		"sky_blend": _cur_sky_blend,
		"fog_color": _cur_fog_color,
		"fog_blend": _cur_fog_blend,
		"fog_density_mult": _cur_fog_density_mult,
		"sun_energy_mult": _cur_sun_energy_mult,
		"sun_color_tint": _cur_sun_color_tint,
		"sun_tint_blend": _cur_sun_tint_blend,
		"lightning_flash": 0.0 if reduced_motion_on else lightning_flash_intensity,
		"lightning_color": _cur_lightning_color,
		"precip_kind": String(prof.get("precip_kind", "none")),
		"precip_intensity": float(prof.get("precip_intensity", 0.0)),
		"wind_vector": get_wind_vector(),
		"wetness": surface_wetness,
		"snow_cover": surface_snow_cover
	}

func get_status_summary() -> Dictionary:
	var prof: Dictionary = get_state_profile(current_state)
	var wind: Vector3 = get_wind_vector()
	var effects: Array[String] = []
	if bool(prof.get("is_crisis", false)):
		effects.append("Crisis Cataclysm")
	if wind.length() >= 10.0:
		effects.append("Strong Crosswinds (Airborne Drift)")
	if float(prof.get("stamina_chill_mult", 1.0)) < 0.99:
		effects.append("Frost Chill (Mitigate w/ Torch [T] or Aura [H])")
	if float(prof.get("spirit_regen_mult", 1.0)) > 1.01:
		effects.append("+15% Spirit Regen Resonance")
	if float(prof.get("wetness_target", 0.0)) >= 0.70:
		effects.append("Wet Surfaces")
	if float(prof.get("snow_target", 0.0)) >= 0.50:
		effects.append("Snow Accumulation")
	return {
		"state": current_state,
		"label": String(prof.get("label", current_state)),
		"is_crisis": bool(prof.get("is_crisis", false)),
		"biome": current_biome,
		"remaining_sec": state_time_remaining,
		"duration_sec": state_duration_sec,
		"wind_vector": wind,
		"wind_speed": wind.length(),
		"wetness": surface_wetness,
		"snow_cover": surface_snow_cover,
		"lightning_flash": lightning_flash_intensity,
		"stamina_chill_mult": float(prof.get("stamina_chill_mult", 1.0)),
		"spirit_regen_mult": float(prof.get("spirit_regen_mult", 1.0)),
		"badge_color": prof.get("badge_color", Color(0.918, 0.878, 0.800)) as Color,
		"effects": effects
	}

func serialize_state() -> Dictionary:
	return {
		"state": current_state,
		"remaining_sec": state_time_remaining,
		"duration_sec": state_duration_sec,
		"biome": current_biome,
		"wind_azimuth_rad": wind_azimuth_rad,
		"wetness": surface_wetness,
		"snow_cover": surface_snow_cover,
		"time_since_last_crisis": _time_since_last_crisis
	}

func deserialize_state(data: Dictionary) -> void:
	if data.is_empty():
		return
	var saved_state: String = String(data.get("state", STATE_CLEAR))
	var dur: float = clampf(float(data.get("duration_sec", 180.0)), 10.0, 3600.0)
	var rem: float = clampf(float(data.get("remaining_sec", dur)), 5.0, dur)
	current_biome = String(data.get("biome", current_biome))
	wind_azimuth_rad = wrapf(float(data.get("wind_azimuth_rad", wind_azimuth_rad)), -PI, PI)
	_time_since_last_crisis = maxf(0.0, float(data.get("time_since_last_crisis", 0.0)))
	var resolved: String = _resolve_state_token(saved_state)
	if resolved.is_empty():
		resolved = STATE_CLEAR
	_apply_state_transition(resolved, dur, true)
	state_time_remaining = rem
	surface_wetness = clampf(float(data.get("wetness", surface_wetness)), 0.0, 1.0)
	surface_snow_cover = clampf(float(data.get("snow_cover", surface_snow_cover)), 0.0, 1.0)
	_push_surface_state_to_world(true)
