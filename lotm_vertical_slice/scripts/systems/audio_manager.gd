class_name AudioManager
extends Node

## Central AudioManager for Legends of the Taros:
## - Manages Master / Music / SFX / Voice / Ambient buses (loaded from res://default_bus_layout.tres + fallback)
## - Pooled 2D AudioStreamPlayer & 3D AudioStreamPlayer3D with anti-repeat variation & pitch jitter
## - Smooth Music crossfading by game state (title, town_day, exploration_day, exploration_night, combat, boss)
## - Layered Ambient crossfading (town, tinkertown, wild, night) + dynamic weather (rain, wind, thunder)
## - Voice playback helper with automatic Music ducking for DialogueAndVoiceSystem
## - Headless-safe with Dummy audio driver (zero engine errors)

static var instance: AudioManager = null

const BUS_MASTER := "Master"
const BUS_MUSIC := "Music"
const BUS_SFX := "SFX"
const BUS_VOICE := "Voice"
const BUS_AMBIENT := "Ambient"

const POOL_2D_SIZE := 16
const POOL_3D_SIZE := 24
const MUSIC_DEFAULT_FADE_SEC := 1.4
const AMBIENT_DEFAULT_FADE_SEC := 2.0

const CUES := {
	# Music tracks
	"music_title": ["res://assets/audio/music/title.ogg"],
	"music_exploration_day": ["res://assets/audio/music/exploration_day.ogg"],
	"music_town_day": ["res://assets/audio/music/town_day.ogg"],
	"music_exploration_night": ["res://assets/audio/music/exploration_night.ogg"],
	"music_combat": ["res://assets/audio/music/combat.ogg"],
	"music_boss": ["res://assets/audio/music/boss.ogg"],

	# UI SFX
	"ui_click": [
		"res://assets/audio/sfx/ui_click_01.ogg",
		"res://assets/audio/sfx/ui_click_02.ogg",
		"res://assets/audio/sfx/ui_click_03.ogg",
	],
	"ui_hover": [
		"res://assets/audio/sfx/ui_hover_01.ogg",
		"res://assets/audio/sfx/ui_hover_02.ogg",
	],
	"ui_confirm": [
		"res://assets/audio/sfx/ui_confirm_01.ogg",
		"res://assets/audio/sfx/ui_confirm_02.ogg",
	],
	"ui_back": [
		"res://assets/audio/sfx/ui_back_01.ogg",
		"res://assets/audio/sfx/ui_back_02.ogg",
	],
	"ui_error": ["res://assets/audio/sfx/ui_error_01.ogg"],

	# Footsteps & Locomotion
	"footstep_stone": [
		"res://assets/audio/sfx/footstep_stone_01.ogg",
		"res://assets/audio/sfx/footstep_stone_02.ogg",
		"res://assets/audio/sfx/footstep_stone_03.ogg",
		"res://assets/audio/sfx/footstep_stone_04.ogg",
	],
	"footstep_grass": [
		"res://assets/audio/sfx/footstep_grass_01.ogg",
		"res://assets/audio/sfx/footstep_grass_02.ogg",
		"res://assets/audio/sfx/footstep_grass_03.ogg",
		"res://assets/audio/sfx/footstep_grass_04.ogg",
	],
	"footstep_wood": [
		"res://assets/audio/sfx/footstep_wood_01.ogg",
		"res://assets/audio/sfx/footstep_wood_02.ogg",
		"res://assets/audio/sfx/footstep_wood_03.ogg",
		"res://assets/audio/sfx/footstep_wood_04.ogg",
	],
	"footstep_snow": [
		"res://assets/audio/sfx/footstep_snow_01.ogg",
		"res://assets/audio/sfx/footstep_snow_02.ogg",
	],
	"jump": [
		"res://assets/audio/sfx/jump_01.ogg",
		"res://assets/audio/sfx/jump_02.ogg",
	],
	"land": [
		"res://assets/audio/sfx/land_01.ogg",
		"res://assets/audio/sfx/land_02.ogg",
	],
	"dodge": [
		"res://assets/audio/sfx/dodge_01.ogg",
		"res://assets/audio/sfx/dodge_02.ogg",
	],

	# Combat SFX
	"swing_light": [
		"res://assets/audio/sfx/swing_light_01.ogg",
		"res://assets/audio/sfx/swing_light_02.ogg",
		"res://assets/audio/sfx/swing_light_03.ogg",
	],
	"swing_heavy": [
		"res://assets/audio/sfx/swing_heavy_01.ogg",
		"res://assets/audio/sfx/swing_heavy_02.ogg",
		"res://assets/audio/sfx/swing_heavy_03.ogg",
	],
	"hit": [
		"res://assets/audio/sfx/hit_01.ogg",
		"res://assets/audio/sfx/hit_02.ogg",
		"res://assets/audio/sfx/hit_03.ogg",
	],
	"crit": [
		"res://assets/audio/sfx/crit_01.ogg",
		"res://assets/audio/sfx/crit_02.ogg",
	],
	"parry": [
		"res://assets/audio/sfx/parry_01.ogg",
		"res://assets/audio/sfx/parry_02.ogg",
		"res://assets/audio/sfx/parry_03.ogg",
	],
	"block": [
		"res://assets/audio/sfx/block_01.ogg",
		"res://assets/audio/sfx/block_02.ogg",
	],
	"shield_shatter": [
		"res://assets/audio/sfx/shield_shatter_01.ogg",
		"res://assets/audio/sfx/shield_shatter_02.ogg",
	],
	"ranged_fire": ["res://assets/audio/sfx/ranged_fire_01.ogg"],
	"arcane_cast": [
		"res://assets/audio/sfx/arcane_cast_01.ogg",
		"res://assets/audio/sfx/arcane_cast_02.ogg",
	],
	"grapple": [
		"res://assets/audio/sfx/grapple_01.ogg",
		"res://assets/audio/sfx/grapple_02.ogg",
	],

	# Enemy Hurt & Death per Creature Family
	"enemy_hurt_beast": [
		"res://assets/audio/sfx/enemy_hurt_beast_01.ogg",
		"res://assets/audio/sfx/enemy_hurt_beast_02.ogg",
	],
	"enemy_death_beast": [
		"res://assets/audio/sfx/enemy_death_beast_01.ogg",
		"res://assets/audio/sfx/enemy_death_beast_02.ogg",
	],
	"enemy_hurt_dragon": [
		"res://assets/audio/sfx/enemy_hurt_dragon_01.ogg",
		"res://assets/audio/sfx/enemy_hurt_dragon_02.ogg",
	],
	"enemy_death_dragon": [
		"res://assets/audio/sfx/enemy_death_dragon_01.ogg",
		"res://assets/audio/sfx/enemy_death_dragon_02.ogg",
	],
	"enemy_hurt_insect": [
		"res://assets/audio/sfx/enemy_hurt_insect_01.ogg",
		"res://assets/audio/sfx/enemy_hurt_insect_02.ogg",
	],
	"enemy_death_insect": [
		"res://assets/audio/sfx/enemy_death_insect_01.ogg",
		"res://assets/audio/sfx/enemy_death_insect_02.ogg",
	],
	"enemy_hurt_aquatic": [
		"res://assets/audio/sfx/enemy_hurt_aquatic_01.ogg",
		"res://assets/audio/sfx/enemy_hurt_aquatic_02.ogg",
	],
	"enemy_death_aquatic": [
		"res://assets/audio/sfx/enemy_death_aquatic_01.ogg",
		"res://assets/audio/sfx/enemy_death_aquatic_02.ogg",
	],
	"enemy_hurt_spirit": [
		"res://assets/audio/sfx/enemy_hurt_spirit_01.ogg",
		"res://assets/audio/sfx/enemy_hurt_spirit_02.ogg",
	],
	"enemy_death_spirit": [
		"res://assets/audio/sfx/enemy_death_spirit_01.ogg",
	],
	"enemy_hurt_construct": [
		"res://assets/audio/sfx/enemy_hurt_construct_01.ogg",
		"res://assets/audio/sfx/enemy_hurt_construct_02.ogg",
	],
	"enemy_death_construct": [
		"res://assets/audio/sfx/enemy_death_construct_01.ogg",
		"res://assets/audio/sfx/enemy_death_construct_02.ogg",
	],
	"enemy_hurt_oni": [
		"res://assets/audio/sfx/enemy_hurt_oni_01.ogg",
		"res://assets/audio/sfx/enemy_hurt_oni_02.ogg",
	],
	"enemy_death_oni": [
		"res://assets/audio/sfx/enemy_death_oni_01.ogg",
		"res://assets/audio/sfx/enemy_death_oni_02.ogg",
	],
	"enemy_hurt_reptile": [
		"res://assets/audio/sfx/enemy_hurt_reptile_01.ogg",
		"res://assets/audio/sfx/enemy_hurt_reptile_02.ogg",
	],
	"enemy_death_reptile": [
		"res://assets/audio/sfx/enemy_death_reptile_01.ogg",
		"res://assets/audio/sfx/enemy_death_reptile_02.ogg",
	],

	# Progression, World & Stations
	"pickup": [
		"res://assets/audio/sfx/pickup_01.ogg",
		"res://assets/audio/sfx/pickup_02.ogg",
		"res://assets/audio/sfx/pickup_03.ogg",
	],
	"level_up": ["res://assets/audio/sfx/level_up_01.ogg"],
	"quest_complete": ["res://assets/audio/sfx/quest_complete_01.ogg"],
	"shrine": [
		"res://assets/audio/sfx/shrine_01.ogg",
		"res://assets/audio/sfx/shrine_02.ogg",
	],
	"portal": [
		"res://assets/audio/sfx/portal_01.ogg",
		"res://assets/audio/sfx/portal_02.ogg",
	],
	"crafting_forge": [
		"res://assets/audio/sfx/crafting_forge_01.ogg",
		"res://assets/audio/sfx/crafting_forge_02.ogg",
	],
	"cauldron_brew": ["res://assets/audio/sfx/cauldron_brew_01.ogg"],

	# Weather & Ambience
	"thunder": [
		"res://assets/audio/ambient/thunder_01.ogg",
		"res://assets/audio/ambient/thunder_02.ogg",
		"res://assets/audio/sfx/thunder_03.ogg",
	],
	"ambient_rain": ["res://assets/audio/ambient/rain_loop.ogg"],
	"ambient_wind": ["res://assets/audio/ambient/wind_loop.ogg"],
	"ambient_town": ["res://assets/audio/ambient/town_ambience.ogg"],
	"ambient_tinkertown": ["res://assets/audio/ambient/tinkertown_ambience.ogg"],
	"ambient_night": ["res://assets/audio/ambient/night_ambience.ogg"],
	"ambient_wild": ["res://assets/audio/ambient/wild_ambience.ogg"],
}

var _stream_cache: Dictionary = {}
var _last_variant_idx: Dictionary = {}

var _sfx_2d_pool: Array[AudioStreamPlayer] = []
var _sfx_2d_cursor: int = 0
var _sfx_3d_pool: Array[AudioStreamPlayer3D] = []
var _sfx_3d_cursor: int = 0

var _music_players: Array[AudioStreamPlayer] = []
var _music_active_slot: int = 0
var _music_weights: Array[float] = [0.0, 0.0]
var _music_fade_speed: float = 1.0
var _current_music_state: String = ""
var _music_duck_db: float = 0.0

var _ambient_base_players: Array[AudioStreamPlayer] = []
var _ambient_base_slot: int = 0
var _ambient_base_weights: Array[float] = [0.0, 0.0]
var _ambient_base_cue: String = ""

var _ambient_rain_player: AudioStreamPlayer
var _ambient_wind_player: AudioStreamPlayer
var _ambient_rain_target: float = 0.0
var _ambient_rain_weight: float = 0.0
var _ambient_wind_target: float = 0.0
var _ambient_wind_weight: float = 0.0

var _voice_player: AudioStreamPlayer
var _voice_3d_player: AudioStreamPlayer3D

# Bound game system references (optional; works standalone in tests too)
var _world: WorldManager
var _player: PlayerController
var _hud: HUDController
var _weather: WeatherCrisisSystem
var _settings: SettingsSystem
var _combat_feedback: CombatFeedbackSystem

# Gameplay state tracking for automatic SFX & dynamic music
var _combat_timer: float = 0.0
var _state_eval_timer: float = 0.0
var _thunder_timer: float = 12.0
var _ui_hover_last_ms: int = 0
var _was_on_floor: bool = true
var _last_y_vel: float = 0.0
var _last_player_pos: Vector3 = Vector3.ZERO
var _step_accum_m: float = 0.0
var _prev_swing_timer: float = 0.0
var _prev_combo_step: int = 0
var _prev_dodge_timer: float = 0.0
var _tracked_enemies: Dictionary = {} # instance_id -> {node, prev_flash, family}
var _hooked_buttons: Dictionary = {} # instance_id -> true
var _bound_instance_ids: Dictionary = {}
var _last_quest_sfx_ms: int = -1000
var _last_played_cue: String = ""
var _last_played_path: String = ""
var current_acoustic_zone: String = "outdoor"
var combat_intensity: float = 0.0

const ACOUSTIC_PRESETS := {
	"outdoor": {"room_size": 0.22, "damping": 0.68, "wet": 0.05, "lowpass_on": false, "cutoff_hz": 20500.0},
	"interior": {"room_size": 0.48, "damping": 0.45, "wet": 0.18, "lowpass_on": false, "cutoff_hz": 18000.0},
	"cave": {"room_size": 0.86, "damping": 0.24, "wet": 0.40, "lowpass_on": false, "cutoff_hz": 15000.0},
	"underwater": {"room_size": 0.72, "damping": 0.80, "wet": 0.34, "lowpass_on": true, "cutoff_hz": 780.0},
}


func _init() -> void:
	if instance == null or not is_instance_valid(instance):
		instance = self
	ensure_audio_buses()
	_build_pools()


func _enter_tree() -> void:
	if instance == null or not is_instance_valid(instance):
		instance = self
	ensure_audio_buses()


func _exit_tree() -> void:
	if instance == self:
		instance = null


func _ready() -> void:
	if instance == null or not is_instance_valid(instance):
		instance = self
	ensure_audio_buses()
	_build_pools()
	if _current_music_state.is_empty():
		set_music_state("title", 0.6)


static func is_headless_audio() -> bool:
	if DisplayServer.get_name() == "headless" or OS.has_feature("headless"):
		return true
	# Real display but no audio device (Dummy driver fallback): treat as headless audio.
	if AudioServer.has_method("get_driver_name"):
		return String(AudioServer.call("get_driver_name")) == "Dummy"
	return false


static var _tts_probe_done: bool = false
static var _tts_probe_ok: bool = false

## True only when OS text-to-speech can actually be used. On Linux, Godot's TTS backend dlopens
## Speech Dispatcher; if it is missing every tts_* call logs `Parameter "synth" is null`.
static func tts_available() -> bool:
	if _tts_probe_done:
		return _tts_probe_ok
	_tts_probe_done = true
	_tts_probe_ok = false
	if is_headless_audio():
		return false
	if not bool(ProjectSettings.get_setting("audio/general/text_to_speech", false)):
		return false
	if OS.get_name() in ["Linux", "FreeBSD", "NetBSD", "OpenBSD", "BSD"]:
		var found := false
		for lib_path in ["/usr/lib/x86_64-linux-gnu/libspeechd.so.2", "/usr/lib/aarch64-linux-gnu/libspeechd.so.2", "/usr/lib64/libspeechd.so.2", "/usr/lib/libspeechd.so.2", "/usr/local/lib/libspeechd.so.2"]:
			if FileAccess.file_exists(lib_path):
				found = true
				break
		if not found:
			return false
	_tts_probe_ok = true
	return true


## Toggles Master bus mute state (returns new muted state, §4.11 audio QA).
static func toggle_master_mute() -> bool:
	var idx := AudioServer.get_bus_index(&"Master")
	if idx == -1:
		return false
	var next_muted := not AudioServer.is_bus_mute(idx)
	AudioServer.set_bus_mute(idx, next_muted)
	return next_muted


static func is_master_muted() -> bool:
	var idx := AudioServer.get_bus_index(&"Master")
	return idx != -1 and AudioServer.is_bus_mute(idx)


static func ensure_audio_buses() -> void:
	if AudioServer.get_bus_count() < 5 and ResourceLoader.exists("res://default_bus_layout.tres"):
		var layout := ResourceLoader.load("res://default_bus_layout.tres") as AudioBusLayout
		if layout != null:
			AudioServer.set_bus_layout(layout)
	var required := [BUS_MUSIC, BUS_SFX, BUS_VOICE, BUS_AMBIENT]
	for bname in required:
		if AudioServer.get_bus_index(bname) == -1:
			var idx := AudioServer.get_bus_count()
			AudioServer.add_bus(idx)
			AudioServer.set_bus_name(idx, bname)
			AudioServer.set_bus_send(idx, BUS_MASTER)


func _safe_bus_name(preferred: String) -> StringName:
	if AudioServer.get_bus_index(preferred) != -1:
		return StringName(preferred)
	return StringName(BUS_MASTER)


func _build_pools() -> void:
	if not _sfx_2d_pool.is_empty():
		return
	var sfx_bus := _safe_bus_name(BUS_SFX)
	var music_bus := _safe_bus_name(BUS_MUSIC)
	var amb_bus := _safe_bus_name(BUS_AMBIENT)
	var voice_bus := _safe_bus_name(BUS_VOICE)

	for i in range(POOL_2D_SIZE):
		var p := AudioStreamPlayer.new()
		p.name = "SFX2D_%d" % i
		p.bus = sfx_bus
		p.max_polyphony = 2
		add_child(p)
		_sfx_2d_pool.append(p)

	for i in range(POOL_3D_SIZE):
		var p3 := AudioStreamPlayer3D.new()
		p3.name = "SFX3D_%d" % i
		p3.bus = sfx_bus
		p3.unit_size = 7.0
		p3.max_distance = 52.0
		p3.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
		add_child(p3)
		_sfx_3d_pool.append(p3)

	for i in range(2):
		var mp := AudioStreamPlayer.new()
		mp.name = "Music_%d" % i
		mp.bus = music_bus
		mp.volume_db = -80.0
		add_child(mp)
		_music_players.append(mp)

		var ap := AudioStreamPlayer.new()
		ap.name = "AmbientBase_%d" % i
		ap.bus = amb_bus
		ap.volume_db = -80.0
		add_child(ap)
		_ambient_base_players.append(ap)

	_ambient_rain_player = AudioStreamPlayer.new()
	_ambient_rain_player.name = "AmbientRain"
	_ambient_rain_player.bus = amb_bus
	_ambient_rain_player.volume_db = -80.0
	add_child(_ambient_rain_player)

	_ambient_wind_player = AudioStreamPlayer.new()
	_ambient_wind_player.name = "AmbientWind"
	_ambient_wind_player.bus = amb_bus
	_ambient_wind_player.volume_db = -80.0
	add_child(_ambient_wind_player)

	_voice_player = AudioStreamPlayer.new()
	_voice_player.name = "VoicePlayer"
	_voice_player.bus = voice_bus
	_voice_player.finished.connect(_on_voice_finished)
	add_child(_voice_player)

	_voice_3d_player = AudioStreamPlayer3D.new()
	_voice_3d_player.name = "VoicePlayer3D"
	_voice_3d_player.bus = voice_bus
	_voice_3d_player.unit_size = 8.0
	_voice_3d_player.max_distance = 36.0
	add_child(_voice_3d_player)


func get_all_cue_names() -> Array[String]:
	var names: Array[String] = []
	for k in CUES.keys():
		names.append(String(k))
	names.sort()
	return names


func get_cue_paths(cue_name: String) -> Array[String]:
	var out: Array[String] = []
	if not CUES.has(cue_name):
		return out
	var arr: Array = CUES[cue_name] as Array
	for item in arr:
		out.append(String(item))
	return out


func resolve_cue_stream(cue_name: String, allow_repeat: bool = false) -> AudioStream:
	if not CUES.has(cue_name):
		return null
	var arr: Array = CUES[cue_name] as Array
	if arr.is_empty():
		return null
	var idx: int = 0
	if arr.size() > 1:
		var last_idx: int = int(_last_variant_idx.get(cue_name, -1))
		idx = randi() % arr.size()
		if not allow_repeat and idx == last_idx:
			idx = (idx + 1 + (randi() % (arr.size() - 1))) % arr.size()
	_last_variant_idx[cue_name] = idx
	var path: String = String(arr[idx])
	_last_played_cue = cue_name
	_last_played_path = path
	return load_audio_stream(path)


func load_audio_stream(path: String, loop_enabled: bool = false) -> AudioStream:
	if path.is_empty():
		return null
	var stream: AudioStream = null
	if _stream_cache.has(path):
		stream = _stream_cache[path] as AudioStream
	else:
		if ResourceLoader.exists(path):
			stream = ResourceLoader.load(path) as AudioStream
		if stream == null and FileAccess.file_exists(path) and path.to_lower().ends_with(".ogg"):
			stream = AudioStreamOggVorbis.load_from_file(path)
		if stream != null:
			_stream_cache[path] = stream
	if stream is AudioStreamOggVorbis:
		(stream as AudioStreamOggVorbis).loop = loop_enabled
	return stream


func _next_2d_player() -> AudioStreamPlayer:
	if _sfx_2d_pool.is_empty():
		_build_pools()
	for _i in range(_sfx_2d_pool.size()):
		var candidate := _sfx_2d_pool[_sfx_2d_cursor]
		_sfx_2d_cursor = (_sfx_2d_cursor + 1) % _sfx_2d_pool.size()
		if not candidate.playing:
			return candidate
	var fallback := _sfx_2d_pool[_sfx_2d_cursor]
	_sfx_2d_cursor = (_sfx_2d_cursor + 1) % _sfx_2d_pool.size()
	return fallback


func _next_3d_player() -> AudioStreamPlayer3D:
	if _sfx_3d_pool.is_empty():
		_build_pools()
	for _i in range(_sfx_3d_pool.size()):
		var candidate := _sfx_3d_pool[_sfx_3d_cursor]
		_sfx_3d_cursor = (_sfx_3d_cursor + 1) % _sfx_3d_pool.size()
		if not candidate.playing:
			return candidate
	var fallback := _sfx_3d_pool[_sfx_3d_cursor]
	_sfx_3d_cursor = (_sfx_3d_cursor + 1) % _sfx_3d_pool.size()
	return fallback


func play_sfx(
	cue_name: String,
	volume_db: float = 0.0,
	pitch_jitter: float = 0.06,
	bus_name: String = BUS_SFX
) -> AudioStreamPlayer:
	var stream := resolve_cue_stream(cue_name)
	if stream == null:
		return null
	var p := _next_2d_player()
	p.stream = stream
	p.bus = _safe_bus_name(bus_name)
	var jitter_db: float = randf_range(-1.0, 0.5) if pitch_jitter > 0.0 else 0.0
	p.volume_db = volume_db + jitter_db
	p.pitch_scale = clampf(1.0 + randf_range(-pitch_jitter, pitch_jitter), 0.65, 1.5) if pitch_jitter > 0.0 else 1.0
	if is_inside_tree():
		p.play()
	return p


func play_sfx_3d(
	cue_name: String,
	world_pos: Vector3,
	volume_db: float = 0.0,
	pitch_jitter: float = 0.07,
	max_distance: float = 52.0
) -> AudioStreamPlayer3D:
	var stream := resolve_cue_stream(cue_name)
	if stream == null:
		return null
	var p := _next_3d_player()
	p.stream = stream
	p.bus = _safe_bus_name(BUS_SFX)
	p.max_distance = maxf(8.0, max_distance)
	var jitter_db: float = randf_range(-1.2, 0.5) if pitch_jitter > 0.0 else 0.0
	p.volume_db = volume_db + jitter_db
	p.pitch_scale = clampf(1.0 + randf_range(-pitch_jitter, pitch_jitter), 0.65, 1.5) if pitch_jitter > 0.0 else 1.0
	if is_inside_tree():
		p.global_position = world_pos
		p.play()
	return p


func play_ui(kind: String = "click") -> AudioStreamPlayer:
	var cue := "ui_" + kind
	if not CUES.has(cue):
		cue = "ui_click"
	var vol := -9.0 if kind == "hover" else -4.0
	var jitter := 0.03 if kind == "hover" else 0.05
	return play_sfx(cue, vol, jitter, BUS_SFX)


static func normalize_creature_family(creature_class_or_species: String) -> String:
	var low := creature_class_or_species.to_lower().strip_edges()
	if low.contains("dragon") or low.contains("wyrm") or low.contains("wyvern") or low.contains("drake") or low.contains("rex"):
		return "dragon"
	if low.contains("insect") or low.contains("mantis") or low.contains("scorpion") or low.contains("scarab") or low.contains("beetle") or low.contains("moth") or low.contains("arachnid"):
		return "insect"
	if low.contains("aquatic") or low.contains("sea") or low.contains("reef") or low.contains("kraken") or low.contains("tide") or low.contains("snapper"):
		return "aquatic"
	if low.contains("spirit") or low.contains("wraith") or low.contains("stag") or low.contains("ghost"):
		return "spirit"
	if low.contains("construct") or low.contains("clockwork") or low.contains("sentinel") or low.contains("golem") or low.contains("gargoyle") or low.contains("steam"):
		return "construct"
	if low.contains("oni") or low.contains("yokai"):
		return "oni"
	if low.contains("reptile") or low.contains("serpent") or low.contains("basilisk"):
		return "reptile"
	return "beast"


func play_enemy_hurt(creature_class_or_species: String, world_pos: Vector3 = Vector3.ZERO, use_3d: bool = true) -> void:
	var fam := normalize_creature_family(creature_class_or_species)
	var cue := "enemy_hurt_" + fam
	if use_3d and is_inside_tree():
		play_sfx_3d(cue, world_pos, -2.5, 0.09, 44.0)
	else:
		play_sfx(cue, -2.5, 0.09)


func play_enemy_death(creature_class_or_species: String, world_pos: Vector3 = Vector3.ZERO, use_3d: bool = true) -> void:
	var fam := normalize_creature_family(creature_class_or_species)
	var cue := "enemy_death_" + fam
	if use_3d and is_inside_tree():
		play_sfx_3d(cue, world_pos, -1.0, 0.08, 52.0)
	else:
		play_sfx(cue, -1.0, 0.08)


func set_music_state(state: String, fade_sec: float = MUSIC_DEFAULT_FADE_SEC) -> void:
	var target_state := state
	var cue := "music_" + target_state
	if not CUES.has(cue):
		target_state = "exploration_day"
		cue = "music_exploration_day"
	if _current_music_state == target_state and _music_players.size() == 2 and _music_players[_music_active_slot].playing:
		return
	_current_music_state = target_state
	_music_fade_speed = 1.0 / maxf(0.08, fade_sec)

	var path: String = String((CUES[cue] as Array)[0])
	var stream := load_audio_stream(path, true)
	if stream == null or _music_players.size() < 2:
		return
	var next_slot := 1 - _music_active_slot
	var next_player := _music_players[next_slot]
	if next_player.stream != stream or not next_player.playing:
		next_player.stream = stream
		next_player.volume_db = -60.0
		_music_weights[next_slot] = 0.0
		if is_inside_tree():
			next_player.play()
	_music_active_slot = next_slot
	_last_played_cue = cue
	_last_played_path = path


func get_music_state() -> String:
	return _current_music_state


func set_ambient_zone(zone_cue: String) -> void:
	if _ambient_base_cue == zone_cue or not CUES.has(zone_cue) or _ambient_base_players.size() < 2:
		return
	_ambient_base_cue = zone_cue
	var path: String = String((CUES[zone_cue] as Array)[0])
	var stream := load_audio_stream(path, true)
	if stream == null:
		return
	var next_slot := 1 - _ambient_base_slot
	var p := _ambient_base_players[next_slot]
	p.stream = stream
	p.volume_db = -60.0
	_ambient_base_weights[next_slot] = 0.0
	if is_inside_tree():
		p.play()
	_ambient_base_slot = next_slot


func set_weather_ambience(weather_state: String, wind_speed: float = 2.0) -> void:
	var wants_rain := weather_state in ["RAIN", "BLOOD_TEMPEST", "ASTRAL_MAELSTROM"]
	_ambient_rain_target = 1.0 if weather_state in ["BLOOD_TEMPEST", "ASTRAL_MAELSTROM"] else (0.78 if wants_rain else 0.0)
	var wind_norm := clampf((wind_speed - 2.5) / 14.0, 0.0, 1.0)
	if weather_state in ["WIND_GALE", "ASH_BLIZZARD", "BLOOD_TEMPEST", "ASTRAL_MAELSTROM"]:
		wind_norm = maxf(wind_norm, 0.72)
	elif weather_state == "SNOW":
		wind_norm = maxf(wind_norm, 0.35)
	_ambient_wind_target = wind_norm


## Voice API for DialogueAndVoiceSystem
func play_voice(
	stream_or_path: Variant,
	_speaker: String = "",
	volume_db: float = 0.0,
	pitch_scale: float = 1.0,
	duck_music_db: float = -4.0
) -> AudioStreamPlayer:
	if _voice_player == null:
		_build_pools()
	var stream: AudioStream = null
	if stream_or_path is AudioStream:
		stream = stream_or_path as AudioStream
	elif stream_or_path is String:
		stream = load_audio_stream(String(stream_or_path), false)
	if stream == null:
		return null
	_voice_player.stop()
	_voice_player.stream = stream
	_voice_player.bus = _safe_bus_name(BUS_VOICE)
	_voice_player.volume_db = volume_db
	_voice_player.pitch_scale = clampf(pitch_scale, 0.65, 1.45)
	_music_duck_db = clampf(duck_music_db, -18.0, 0.0)
	if is_inside_tree():
		_voice_player.play()
	return _voice_player


func play_voice_3d(
	stream_or_path: Variant,
	world_pos: Vector3,
	_speaker: String = "",
	volume_db: float = 0.0,
	pitch_scale: float = 1.0
) -> AudioStreamPlayer3D:
	if _voice_3d_player == null:
		_build_pools()
	var stream: AudioStream = null
	if stream_or_path is AudioStream:
		stream = stream_or_path as AudioStream
	elif stream_or_path is String:
		stream = load_audio_stream(String(stream_or_path), false)
	if stream == null:
		return null
	_voice_3d_player.stop()
	_voice_3d_player.stream = stream
	_voice_3d_player.bus = _safe_bus_name(BUS_VOICE)
	_voice_3d_player.volume_db = volume_db
	_voice_3d_player.pitch_scale = clampf(pitch_scale, 0.65, 1.45)
	if is_inside_tree():
		_voice_3d_player.global_position = world_pos
		_voice_3d_player.play()
	return _voice_3d_player


func stop_voice() -> void:
	if _voice_player != null:
		_voice_player.stop()
	if _voice_3d_player != null:
		_voice_3d_player.stop()
	_music_duck_db = 0.0


func is_voice_playing() -> bool:
	var p2 := _voice_player != null and _voice_player.playing
	var p3 := _voice_3d_player != null and _voice_3d_player.playing
	return p2 or p3


func _on_voice_finished() -> void:
	_music_duck_db = 0.0


func apply_bus_volumes(
	master_vol: float,
	music_vol: float,
	sfx_vol: float,
	voice_vol: float,
	ambient_vol: float
) -> void:
	ensure_audio_buses()
	_set_bus_linear(BUS_MASTER, master_vol)
	_set_bus_linear(BUS_MUSIC, music_vol)
	_set_bus_linear(BUS_SFX, sfx_vol)
	_set_bus_linear(BUS_VOICE, voice_vol)
	_set_bus_linear(BUS_AMBIENT, ambient_vol)


func _set_bus_linear(bus_name: String, vol: float) -> void:
	var idx := AudioServer.get_bus_index(bus_name)
	if idx == -1:
		return
	var clamped := clampf(vol, 0.0, 1.0)
	if clamped <= 0.005:
		AudioServer.set_bus_mute(idx, true)
	else:
		AudioServer.set_bus_mute(idx, false)
		AudioServer.set_bus_volume_db(idx, linear_to_db(clamped))


func bind_game_systems(
	world_mgr: WorldManager,
	player_node: PlayerController,
	hud_node: HUDController,
	combat_fb: CombatFeedbackSystem,
	weather_sys: WeatherCrisisSystem,
	settings_sys: SettingsSystem,
	progression_sys: ProgressionSystem,
	combat_sys: CombatAndCraftingSystem,
	teleport_sys: TeleportSystem,
	story_sys: StoryAndFactionSystem
) -> void:
	_world = world_mgr
	_player = player_node
	_hud = hud_node
	_combat_feedback = combat_fb
	_weather = weather_sys
	_settings = settings_sys

	if _player != null and is_instance_valid(_player):
		_last_player_pos = _player.global_position
		_was_on_floor = _player.is_on_floor()

	if get_tree() != null:
		if not get_tree().node_added.is_connected(_on_tree_node_added):
			get_tree().node_added.connect(_on_tree_node_added)
		_scan_existing_tree_nodes(get_tree().root)

	if progression_sys != null and not _bound_instance_ids.has(progression_sys.get_instance_id()):
		_bound_instance_ids[progression_sys.get_instance_id()] = true
		progression_sys.leveled_up.connect(func(_lvl: int): play_sfx("level_up", -1.5, 0.02))
		progression_sys.pathway_awakened.connect(func(_p: String, _r: int): play_sfx("shrine", -1.0, 0.03))

	if combat_sys != null and not _bound_instance_ids.has(combat_sys.get_instance_id()):
		_bound_instance_ids[combat_sys.get_instance_id()] = true
		combat_sys.item_crafted.connect(func(_item: String, _rar: int): play_sfx("crafting_forge", -2.0, 0.05))

	if teleport_sys != null and not _bound_instance_ids.has(teleport_sys.get_instance_id()):
		_bound_instance_ids[teleport_sys.get_instance_id()] = true
		teleport_sys.teleport_executed.connect(func(_d: String, pos: Vector3): play_sfx_3d("portal", pos, -1.0, 0.04))
		teleport_sys.waygate_discovered.connect(func(_g: String): play_sfx("shrine", -2.0, 0.04))

	if story_sys != null and not _bound_instance_ids.has(story_sys.get_instance_id()):
		_bound_instance_ids[story_sys.get_instance_id()] = true
		var play_qc := func():
			var now_ms := Time.get_ticks_msec()
			if now_ms - _last_quest_sfx_ms < 150:
				return
			_last_quest_sfx_ms = now_ms
			play_sfx("quest_complete", -2.0, 0.02)
		story_sys.achievement_unlocked.connect(func(_t: String, _d: String): play_qc.call())
		story_sys.mission_completed.connect(func(_c: String, _t: String, _r: String): play_qc.call())

	if _weather != null:
		_weather.weather_changed.connect(func(_prev: String, next_state: String, _crisis: bool):
			set_weather_ambience(next_state, _weather.get_wind_vector().length())
			if next_state in ["RAIN", "BLOOD_TEMPEST", "ASTRAL_MAELSTROM"]:
				play_sfx("thunder", -3.0, 0.08)
		)
		set_weather_ambience(_weather.current_state, _weather.get_wind_vector().length())

	if _combat_feedback != null:
		_combat_feedback.impact_triggered.connect(func(_amt: float, _heavy: bool):
			_combat_timer = 8.0
		)

	var bus := TarosEventBus.get_bus()
	if not _bound_instance_ids.has(bus.get_instance_id()):
		_bound_instance_ids[bus.get_instance_id()] = true
		bus.combat_intensity_changed.connect(func(intensity: float, _cnt: int):
			set_combat_intensity(intensity)
		)
		bus.enemy_posture_broken.connect(func(_en: Node3D, _sp: String, wpos: Vector3):
			play_sfx_3d("shield_shatter", wpos + Vector3(0.0, 1.2, 0.0), -1.0, 0.04, 34.0)
			_combat_timer = 10.0
		)

	if _player != null:
		_player.combat_hit_landed.connect(func(_enemy: EnemyEntity):
			_combat_timer = 8.0
		)
		_player.status_message.connect(_on_player_status_message)


func _on_player_status_message(msg: String) -> void:
	var low := msg.to_lower()
	if low.contains("dodge roll"):
		play_sfx("dodge", -2.5, 0.07)
	elif low.contains("bullet jump"):
		play_sfx("dodge", -2.0, 0.08)
	elif low.contains("parry"):
		play_sfx("parry", -1.5, 0.05)
	elif low.contains("blocked"):
		play_sfx("block", -2.0, 0.06)
	elif low.contains("grappled with"):
		play_sfx("grapple", -2.5, 0.06)
	elif low.contains("harvested"):
		if low.contains("ore") or low.contains("vein") or low.contains("crystal") or low.contains("geode") or low.contains("obsidian") or low.contains("gold") or low.contains("stone"):
			play_sfx("hit", -3.5, 0.12)
		play_sfx("pickup", -2.0, 0.06)
	elif low.contains("loot:") or low.contains("acquired") or low.contains("bought"):
		play_sfx("pickup", -2.5, 0.06)
	elif low.contains("brewed"):
		play_sfx("cauldron_brew", -2.0, 0.05)
	elif low.contains("forged"):
		play_sfx("crafting_forge", -2.0, 0.05)
	elif low.contains("shrine") or low.contains("awakened"):
		play_sfx("shrine", -2.0, 0.04)


func _scan_existing_tree_nodes(root_node: Node) -> void:
	if root_node == null:
		return
	_on_tree_node_added(root_node)
	for c in root_node.get_children():
		_scan_existing_tree_nodes(c)


func _on_tree_node_added(node: Node) -> void:
	if node is BaseButton:
		var bid := node.get_instance_id()
		if not _hooked_buttons.has(bid):
			_hooked_buttons[bid] = true
			var btn := node as BaseButton
			btn.pressed.connect(func():
				if not is_instance_valid(btn):
					return
				var txt := ""
				if btn is Button:
					txt = (btn as Button).text.to_lower()
				if txt.contains("back") or txt.contains("close") or txt.contains("cancel") or txt.contains("quit") or txt.contains("return"):
					play_ui("back")
				elif txt.contains("confirm") or txt.contains("start") or txt.contains("enter") or txt.contains("forge") or txt.contains("buy") or txt.contains("save") or txt.contains("continue"):
					play_ui("confirm")
				else:
					play_ui("click")
			)
			btn.mouse_entered.connect(func():
				var now_ms := Time.get_ticks_msec()
				if now_ms - _ui_hover_last_ms >= 55:
					_ui_hover_last_ms = now_ms
					play_ui("hover")
			)
	elif node is EnemyEntity:
		var eid := node.get_instance_id()
		if not _tracked_enemies.has(eid):
			var enemy := node as EnemyEntity
			var fam := normalize_creature_family(enemy.creature_class if not enemy.creature_class.is_empty() else enemy.species_name)
			_tracked_enemies[eid] = {"node": enemy, "prev_flash": 0.0, "family": fam}
			enemy.defeated.connect(func(_t: String, _r: Dictionary):
				if is_instance_valid(enemy):
					var f := normalize_creature_family(enemy.creature_class if not enemy.creature_class.is_empty() else enemy.species_name)
					play_enemy_death(f, enemy.global_position, true)
			)


func _process(delta: float) -> void:
	if delta <= 0.0:
		return
	_update_music_crossfade(delta)
	_update_ambient_layers(delta)
	if _combat_timer > 0.0:
		_combat_timer = maxf(0.0, _combat_timer - delta)

	_poll_player_foley(delta)
	_poll_enemy_hurt_cues()

	_state_eval_timer -= delta
	if _state_eval_timer <= 0.0:
		_state_eval_timer = 0.45
		_evaluate_music_and_ambient_state()


func _update_music_crossfade(delta: float) -> void:
	if _music_players.size() < 2:
		return
	for i in range(2):
		var target := 1.0 if i == _music_active_slot else 0.0
		_music_weights[i] = move_toward(_music_weights[i], target, delta * _music_fade_speed)
		var w: float = _music_weights[i]
		var p := _music_players[i]
		if w <= 0.004:
			p.volume_db = -80.0
			if p.playing and i != _music_active_slot:
				p.stop()
		else:
			p.volume_db = linear_to_db(w) + _music_duck_db


func _update_ambient_layers(delta: float) -> void:
	var amb_speed := 1.0 / AMBIENT_DEFAULT_FADE_SEC
	if _ambient_base_players.size() == 2:
		for i in range(2):
			var target := 1.0 if i == _ambient_base_slot else 0.0
			_ambient_base_weights[i] = move_toward(_ambient_base_weights[i], target, delta * amb_speed)
			var w: float = _ambient_base_weights[i]
			var p := _ambient_base_players[i]
			if w <= 0.004:
				p.volume_db = -80.0
				if p.playing and i != _ambient_base_slot:
					p.stop()
			else:
				p.volume_db = linear_to_db(w) - 4.0

	_ambient_rain_weight = move_toward(_ambient_rain_weight, _ambient_rain_target, delta * 0.6)
	if _ambient_rain_player != null:
		if _ambient_rain_weight > 0.005:
			if _ambient_rain_player.stream == null:
				_ambient_rain_player.stream = load_audio_stream(String((CUES["ambient_rain"] as Array)[0]), true)
			if is_inside_tree() and not _ambient_rain_player.playing and _ambient_rain_player.stream != null:
				_ambient_rain_player.play()
			_ambient_rain_player.volume_db = linear_to_db(_ambient_rain_weight) - 3.0
		else:
			_ambient_rain_player.volume_db = -80.0
			if _ambient_rain_player.playing:
				_ambient_rain_player.stop()

	_ambient_wind_weight = move_toward(_ambient_wind_weight, _ambient_wind_target, delta * 0.5)
	if _ambient_wind_player != null:
		if _ambient_wind_weight > 0.005:
			if _ambient_wind_player.stream == null:
				_ambient_wind_player.stream = load_audio_stream(String((CUES["ambient_wind"] as Array)[0]), true)
			if is_inside_tree() and not _ambient_wind_player.playing and _ambient_wind_player.stream != null:
				_ambient_wind_player.play()
			_ambient_wind_player.volume_db = linear_to_db(_ambient_wind_weight) - 4.0
		else:
			_ambient_wind_player.volume_db = -80.0
			if _ambient_wind_player.playing:
				_ambient_wind_player.stop()

	if _ambient_rain_target > 0.5 and _hud != null and _hud.game_started:
		_thunder_timer -= delta
		if _thunder_timer <= 0.0:
			_thunder_timer = randf_range(12.0, 26.0)
			var offset := Vector3(randf_range(-18.0, 18.0), 12.0, randf_range(-18.0, 18.0))
			var base_pos := _player.global_position if (_player != null and is_instance_valid(_player)) else Vector3.ZERO
			play_sfx_3d("thunder", base_pos + offset, -2.5, 0.12, 80.0)


func _evaluate_music_and_ambient_state() -> void:
	if _hud == null and _world == null and _player == null:
		return
	if _hud != null and not _hud.game_started:
		set_music_state("title", 1.2)
		set_ambient_zone("ambient_wild")
		return

	var is_night := false
	if _world != null and is_instance_valid(_world):
		var hour := (_world.time_of_day_sec / WorldManager.DAY_CYCLE_SECONDS) * 24.0
		is_night = hour < 5.5 or hour >= 19.5

	var in_town := false
	var in_tinkertown := false
	var near_boss := false
	var near_combat := _combat_timer > 0.0

	if _player != null and is_instance_valid(_player):
		var ppos := _player.global_position
		if Vector2(ppos.x, ppos.z).length() < 48.0:
			in_town = true
		elif _world != null and is_instance_valid(_world):
			var region := _world.get_region_name(ppos)
			if region.contains("Tinkertown") or region.contains("Ironspire") or region.contains("Dawnlight"):
				in_town = true
				in_tinkertown = region.contains("Tinkertown")

		for eid in _tracked_enemies.keys():
			var rec: Dictionary = _tracked_enemies[eid] as Dictionary
			var raw_node: Variant = rec.get("node")
			if not is_instance_valid(raw_node):
				continue
			var en: EnemyEntity = raw_node as EnemyEntity
			if en == null or not en.is_inside_tree():
				continue
			var d := ppos.distance_to(en.global_position)
			if (en.tier == "Boss" or en.temperament == "Alpha") and d < 42.0 and (en.provoked or d < 24.0):
				near_boss = true
			elif en.provoked and d < 26.0:
				near_combat = true

	if near_boss:
		set_music_state("boss", 1.0)
	elif near_combat:
		set_music_state("combat", 0.9)
	elif is_night:
		set_music_state("exploration_night", 2.0)
	elif in_town:
		set_music_state("town_day", 1.8)
	else:
		set_music_state("exploration_day", 1.8)

	if in_tinkertown:
		set_ambient_zone("ambient_tinkertown")
	elif in_town:
		set_ambient_zone("ambient_town")
	elif is_night:
		set_ambient_zone("ambient_night")
	else:
		set_ambient_zone("ambient_wild")

	if _weather != null and is_instance_valid(_weather):
		set_weather_ambience(_weather.current_state, _weather.get_wind_vector().length())


func _poll_player_foley(delta: float) -> void:
	if _player == null or not is_instance_valid(_player) or not _player.is_inside_tree():
		return
	if _hud != null and not _hud.game_started:
		_last_player_pos = _player.global_position
		_was_on_floor = _player.is_on_floor()
		return

	var on_floor := _player.is_on_floor()
	var pos := _player.global_position
	var vel := _player.velocity

	if _was_on_floor and not on_floor and vel.y > 2.2 and not _player.is_flying:
		play_sfx_3d("jump", pos, -4.0, 0.08, 22.0)
	elif not _was_on_floor and on_floor and _last_y_vel < -4.5 and not _player.is_flying:
		var impact_db := clampf(-8.0 + absf(_last_y_vel) * 0.25, -8.0, -1.0)
		play_sfx_3d("land", pos, impact_db, 0.08, 24.0)

	_was_on_floor = on_floor
	_last_y_vel = vel.y

	if on_floor and not _player.ui_blocking_input and not _player.is_flying:
		var horiz_dist := Vector2(pos.x - _last_player_pos.x, pos.z - _last_player_pos.z).length()
		if horiz_dist < 4.0:
			_step_accum_m += horiz_dist
			var sprinting_now := Vector2(vel.x, vel.z).length() > 7.2
			var stride_m := 2.35 if sprinting_now else 1.85
			if _step_accum_m >= stride_m:
				_step_accum_m = 0.0
				var step_cue := _detect_surface_footstep_cue(pos)
				play_sfx_3d(step_cue, pos, -4.5 if sprinting_now else -6.5, 0.09, 20.0)
	else:
		_step_accum_m = 0.0
	_last_player_pos = pos

	# Swing light/heavy detection
	if _player.swing_anim_timer > 0.14 and _prev_swing_timer <= 0.05:
		var heavy := _player.combo_step == 3
		play_sfx_3d("swing_heavy" if heavy else "swing_light", pos + Vector3(0.0, 1.1, 0.0), -2.5, 0.07, 28.0)
	_prev_swing_timer = _player.swing_anim_timer
	_prev_combo_step = _player.combo_step

	if _player.dodge_iframe_timer > 0.25 and _prev_dodge_timer <= 0.05:
		play_sfx_3d("dodge", pos + Vector3(0.0, 0.9, 0.0), -3.0, 0.08, 24.0)
	_prev_dodge_timer = _player.dodge_iframe_timer

	var next_zone: String = _detect_acoustic_zone(pos)
	if next_zone != current_acoustic_zone:
		set_acoustic_environment(next_zone)

	var _unused := delta


func _detect_acoustic_zone(pos: Vector3) -> String:
	if pos.y < -0.35:
		return "underwater"
	if _world != null and is_instance_valid(_world):
		if _world.is_position_in_cave(pos):
			return "cave"
		var bldg: Dictionary = _world.is_position_inside_building(pos)
		if not bldg.is_empty():
			return "interior"
	return "outdoor"


func set_acoustic_environment(zone: String) -> void:
	var target_zone: String = zone if ACOUSTIC_PRESETS.has(zone) else "outdoor"
	var prev_zone: String = current_acoustic_zone
	current_acoustic_zone = target_zone
	var preset: Dictionary = ACOUSTIC_PRESETS[target_zone] as Dictionary
	var sfx_idx: int = AudioServer.get_bus_index(BUS_SFX)
	if sfx_idx != -1:
		var fx_count: int = AudioServer.get_bus_effect_count(sfx_idx)
		for i in range(fx_count):
			var fx: AudioEffect = AudioServer.get_bus_effect(sfx_idx, i)
			if fx is AudioEffectReverb:
				var rev: AudioEffectReverb = fx as AudioEffectReverb
				rev.room_size = float(preset.get("room_size", 0.22))
				rev.damping = float(preset.get("damping", 0.68))
				rev.wet = float(preset.get("wet", 0.05))
			elif fx is AudioEffectLowPassFilter:
				var lpf: AudioEffectLowPassFilter = fx as AudioEffectLowPassFilter
				lpf.cutoff_hz = float(preset.get("cutoff_hz", 20500.0))
				AudioServer.set_bus_effect_enabled(sfx_idx, i, bool(preset.get("lowpass_on", false)))
	if prev_zone != target_zone:
		TarosEventBus.get_bus().acoustic_zone_changed.emit(prev_zone, target_zone)


func set_combat_intensity(level: float) -> void:
	combat_intensity = clampf(level, 0.0, 1.0)
	if combat_intensity > 0.05:
		_combat_timer = maxf(_combat_timer, 4.0 + combat_intensity * 4.0)


func _detect_surface_footstep_cue(pos: Vector3) -> String:
	var flat_dist := Vector2(pos.x, pos.z).length()
	if flat_dist < 44.0:
		return "footstep_stone"
	if _world != null and is_instance_valid(_world):
		var biome: String = _world.get_biome_at(pos.x, pos.z)
		if biome.contains("Tundra") or biome.contains("Skyreach"):
			return "footstep_snow"
		if biome.contains("Coast") or biome.contains("Harbor") or biome.contains("Marshes"):
			if pos.y >= -0.2 and pos.y <= 1.8 and flat_dist > 80.0:
				return "footstep_wood"
		if biome.contains("Tinkertown") or biome.contains("Ironspire") or biome.contains("Canyons") or biome.contains("Ashlands"):
			return "footstep_stone"
	return "footstep_grass"


func _poll_enemy_hurt_cues() -> void:
	var dead_ids: Array = []
	for eid in _tracked_enemies.keys():
		var rec: Dictionary = _tracked_enemies[eid] as Dictionary
		var raw_node: Variant = rec.get("node")
		if not is_instance_valid(raw_node):
			dead_ids.append(eid)
			continue
		var en: EnemyEntity = raw_node as EnemyEntity
		if en == null:
			dead_ids.append(eid)
			continue
		var prev_f: float = float(rec.get("prev_flash", 0.0))
		if en.hit_flash_timer > 0.10 and prev_f <= 0.05:
			var fam: String = String(rec.get("family", "beast"))
			play_enemy_hurt(fam, en.global_position + Vector3(0.0, 1.0, 0.0), true)
			_combat_timer = 8.0
		rec["prev_flash"] = en.hit_flash_timer
	for did in dead_ids:
		_tracked_enemies.erase(did)
