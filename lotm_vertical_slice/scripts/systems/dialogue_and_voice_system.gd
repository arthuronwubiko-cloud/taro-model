class_name DialogueAndVoiceSystem
extends Node

## Multi-Voice Pre-Recorded Dialogue, Cutscene, Bark & Ambient Whisper System:
## - Plays offline-generated OGG voice acting across 11+ distinct commercial-OK voices
##   mapped via res://data/voice_cast.json (narrator, 18 NPCs, villains, player barks, whispers)
## - Routes playback through the "Voice" audio bus (via AudioManager when present, or a
##   dedicated Voice-bus AudioStreamPlayer fallback)
## - Renders live typewriter subtitles synchronized to voice playback
## - Keeps optional OS TTS only as a silent fallback for unscripted lines (zero dev-facing hints)

signal line_started(speaker: String, full_text: String, is_cutscene: bool)
signal typewriter_updated(speaker: String, visible_text: String, is_cutscene: bool)
signal sequence_finished(sequence_id: String)
signal ambient_whisper_heard(speaker: String, whisper_text: String)
signal dialogue_state_changed(is_playing: bool, is_cutscene: bool)
signal voice_clip_started(speaker: String, voice_id: String, res_path: String)

const VOICE_CAST_PATH := "res://data/voice_cast.json"

const VOICE_PROFILES := {
	"Chronicler":         {"voice_id": "chronicler",            "pitch": 0.96, "rate": 0.94},
	"Forgemaster Kaelen": {"voice_id": "npc_forgemaster",       "pitch": 0.92, "rate": 0.96},
	"Merchant Amara":     {"voice_id": "npc_merchant",          "pitch": 1.05, "rate": 1.05},
	"Alchemist Vesper":   {"voice_id": "npc_alchemist",         "pitch": 0.97, "rate": 0.94},
	"Captain Thorne":     {"voice_id": "npc_captain",           "pitch": 0.93, "rate": 1.02},
	"Machinist Orin":     {"voice_id": "npc_orin",              "pitch": 1.04, "rate": 1.10},
	"Archivist Maren":    {"voice_id": "npc_archivist",         "pitch": 0.98, "rate": 0.93},
	"Constable Bram":     {"voice_id": "npc_constable",         "pitch": 0.96, "rate": 1.00},
	"Oracle Sybil":       {"voice_id": "npc_oracle",            "pitch": 1.03, "rate": 0.91},
	"Barkeep Doren":      {"voice_id": "npc_barkeep",           "pitch": 1.04, "rate": 1.06},
	"Clocksmith Tilda":   {"voice_id": "npc_tilda",             "pitch": 1.10, "rate": 1.12},
	"Inventor Vane":      {"voice_id": "npc_vane",              "pitch": 1.05, "rate": 1.14},
	"Quartermaster Rell": {"voice_id": "npc_rell",              "pitch": 0.98, "rate": 1.00},
	"Navigator Isolde":   {"voice_id": "npc_isolde",            "pitch": 1.01, "rate": 1.00},
	"Ranger Sylva":       {"voice_id": "npc_sylva",             "pitch": 1.03, "rate": 1.04},
	"Nomad Tariq":        {"voice_id": "npc_tariq",             "pitch": 0.98, "rate": 0.98},
	"Frostwarden Bjorn":  {"voice_id": "npc_bjorn",             "pitch": 0.90, "rate": 0.90},
	"Master Kenji":       {"voice_id": "npc_armament_tutor",    "pitch": 0.96, "rate": 0.93},
	"Seer Kora":          {"voice_id": "npc_observation_tutor", "pitch": 1.03, "rate": 0.97},
	"Shrine Whisper":     {"voice_id": "shrine_whisper",        "pitch": 0.92, "rate": 0.87},
	"Passing Whisper":    {"voice_id": "whisper_a",             "pitch": 1.00, "rate": 0.98},
	"Townsfolk":          {"voice_id": "townsfolk",             "pitch": 1.02, "rate": 1.00},
	"Oni Hanpon":         {"voice_id": "villain_oni_hanpon",    "pitch": 0.82, "rate": 0.94},
	"Oni Tennen Suit":    {"voice_id": "villain_oni_tennen",    "pitch": 0.86, "rate": 0.96},
	"Obsidian Oni":       {"voice_id": "villain_oni_hanpon",    "pitch": 0.82, "rate": 0.94},
	"Alpha Taros Rex":    {"voice_id": "villain_alpha_rex",     "pitch": 0.79, "rate": 0.88},
	"Alley Gargoyle":     {"voice_id": "villain_gargoyle",      "pitch": 0.85, "rate": 1.06},
	"Player (Male)":      {"voice_id": "player_male",           "pitch": 0.98, "rate": 1.08},
	"Player (Female)":    {"voice_id": "player_female",         "pitch": 1.02, "rate": 1.08},
	"Player (Neutral)":   {"voice_id": "player_neutral",        "pitch": 1.00, "rate": 1.08},
}

const WHISPER_OPENERS: Array[String] = [
	"Did you hear that?",
	"Keep your voice down...",
	"They say the mist remembers...",
	"Mark my words, traveler...",
	"Someone by the lanterns swore...",
	"Listen closely to the wind..."
]

const WHISPER_BIOME_RUMORS := {
	"Dawnlight Hub Plaza": [
		"another Unawakened mortal touched a Shrine last night and came back glowing.",
		"Merchant Amara adjusts her ledger whenever a rare bloodline walks past.",
		"the old Tarot cards have been shuffling themselves inside the Library vaults.",
		"a Neutral Banner buys more peace than a pouch of sovereigns these days."
	],
	"Tinkertown Clockwork District": [
		"the Grand Gear-Spire skipped a beat at midnight — Machinist Orin hasn't slept since.",
		"Clockwork Stalkers have been humming an old Fifth Epoch lullaby in the alleys.",
		"Inventor Vane thinks the Astral Waygates are pulling power straight from the gears."
	],
	"Emerald Whisperwoods": [
		"Thorn Raptors hunt in pairs beneath the canopy — watch the ferns.",
		"a Glimmer Stag was seen drinking near the northern Shrine at dusk."
	],
	"Sunscorch Desert": [
		"Mirage Serpents burrow beneath the red dunes until you step right over them.",
		"Nomad Tariq says the desert sun reveals shrines that night tries to hide."
	],
	"Frostpeak Tundra": [
		"Glacial Mammoths won't charge unless you strike first, but Frost Direwolves never wait.",
		"Rime Drakes circle the ice spires whenever a storm rolls off the sea."
	],
	"Obsidian Ashlands": [
		"the Alpha Taros Rex shook the basalt ridges an hour ago.",
		"only fools enter the Ashlands without a forged blade or an awakened Sequence."
	],
	"Harbor of Dawn": [
		"Captain Thorne swears a Reef Leviathan shadowed his galleon past the lighthouse.",
		"every gale from the Endless Sea carries salt and old prophecies."
	]
}

const WHISPER_CLOSERS: Array[String] = [
	"Stay sharp out there.",
	"The Day has truly come.",
	"Don't say I didn't warn you.",
	"May the cards turn kindly for you.",
	"Hush — here comes someone now."
]

var is_playing: bool = false
var is_cutscene_active: bool = false
var current_sequence_id: String = ""
var queue: Array = []
var active_speaker: String = ""
var active_full_text: String = ""
var active_voice_file: String = ""
var visible_chars: float = 0.0
var chars_per_sec: float = 44.0
var line_hold_timer: float = 0.0

var tts_enabled: bool = true:
	set(val):
		tts_enabled = val
		if not tts_enabled:
			stop_voice()

var voice_volume: float = 0.85:
	set(val):
		voice_volume = clampf(val, 0.0, 1.0)
		if voice_volume <= 0.005:
			stop_voice()
		elif _voice_player != null and is_instance_valid(_voice_player):
			if AudioServer.get_bus_index(&"Voice") == -1:
				_voice_player.volume_db = linear_to_db(maxf(0.001, voice_volume))

var ambient_volume: float = 0.45
var ambient_whispers_enabled: bool = true
var voice_rate_scale: float = 1.0
var subtitles_enabled: bool = true
var cached_voice_id: String = ""
var whisper_cooldown: float = 18.0
var voice_hint: String = "" # Always empty; pre-recorded OGG voices require zero OS packages.

var _voice_cast_data: Dictionary = {}
var _cast_loaded: bool = false
var _stream_cache: Dictionary = {}
var _voice_player: AudioStreamPlayer = null
var _whisper_player: AudioStreamPlayer = null
var _bark_player: AudioStreamPlayer = null
var _last_bark_ms: int = -10000
var _last_taunt_ms: int = -10000
var _last_used_audio_manager: bool = false

func _is_headless_audio_disabled() -> bool:
	return DisplayServer.get_name() == "headless" or OS.has_feature("headless")

func _enter_tree() -> void:
	_ensure_local_players()

func _ready() -> void:
	_ensure_voice_cast_loaded()
	_ensure_local_players()
	if _is_headless_audio_disabled():
		cached_voice_id = ""
		return
	# Silent optional OS TTS fallback only when an unscripted runtime line has no OGG file
	var voices := DisplayServer.tts_get_voices_for_language("en")
	if not voices.is_empty():
		cached_voice_id = voices[0]

func _ensure_voice_cast_loaded() -> void:
	if _cast_loaded:
		return
	_cast_loaded = true
	if not FileAccess.file_exists(VOICE_CAST_PATH):
		return
	var f := FileAccess.open(VOICE_CAST_PATH, FileAccess.READ)
	if f == null:
		return
	var raw_txt := f.get_as_text()
	f.close()
	var parsed: Variant = JSON.parse_string(raw_txt)
	if parsed is Dictionary:
		_voice_cast_data = parsed as Dictionary

func _ensure_local_players() -> void:
	var target_bus: StringName = &"Voice" if AudioServer.get_bus_index(&"Voice") != -1 else &"Master"
	if _voice_player == null or not is_instance_valid(_voice_player):
		_voice_player = AudioStreamPlayer.new()
		_voice_player.name = "DialogueVoicePlayer"
		_voice_player.bus = target_bus
		add_child(_voice_player)
	if _whisper_player == null or not is_instance_valid(_whisper_player):
		_whisper_player = AudioStreamPlayer.new()
		_whisper_player.name = "AmbientWhisperPlayer"
		_whisper_player.bus = target_bus
		add_child(_whisper_player)
	if _bark_player == null or not is_instance_valid(_bark_player):
		_bark_player = AudioStreamPlayer.new()
		_bark_player.name = "CombatBarkPlayer"
		_bark_player.bus = target_bus
		add_child(_bark_player)

func _get_audio_manager() -> Node:
	var par := get_parent()
	if par != null:
		var sibling := par.get_node_or_null("AudioManager")
		if sibling != null and is_instance_valid(sibling):
			return sibling
	if not is_inside_tree():
		return null
	var tree := get_tree()
	if tree != null and tree.root != null:
		var root_am := tree.root.get_node_or_null("AudioManager")
		if root_am != null and is_instance_valid(root_am):
			return root_am
		if tree.current_scene != null:
			var scene_am := tree.current_scene.get_node_or_null("AudioManager")
			if scene_am != null and is_instance_valid(scene_am):
				return scene_am
	return null

func _load_ogg_stream(res_path: String) -> AudioStream:
	if res_path.is_empty():
		return null
	if _stream_cache.has(res_path):
		var cached: AudioStream = _stream_cache[res_path] as AudioStream
		return cached
	var stream: AudioStream = null
	if ResourceLoader.exists(res_path):
		stream = ResourceLoader.load(res_path) as AudioStream
	if stream == null and FileAccess.file_exists(res_path):
		stream = AudioStreamOggVorbis.load_from_file(res_path)
	if stream != null:
		_stream_cache[res_path] = stream
	return stream

func get_voice_cast_data() -> Dictionary:
	_ensure_voice_cast_loaded()
	return _voice_cast_data

func get_distinct_voice_count() -> int:
	_ensure_voice_cast_loaded()
	var voices_dict: Dictionary = _voice_cast_data.get("voices", {}) as Dictionary
	return voices_dict.size()

func get_voice_profile_for_speaker(speaker_or_npc_id: String) -> Dictionary:
	_ensure_voice_cast_loaded()
	var s2v: Dictionary = _voice_cast_data.get("speaker_to_voice", {}) as Dictionary
	var voices_dict: Dictionary = _voice_cast_data.get("voices", {}) as Dictionary
	var vid: String = String(s2v.get(speaker_or_npc_id, ""))
	if vid.is_empty() and VOICE_PROFILES.has(speaker_or_npc_id):
		var prof: Dictionary = VOICE_PROFILES[speaker_or_npc_id] as Dictionary
		vid = String(prof.get("voice_id", ""))
	if not vid.is_empty() and voices_dict.has(vid):
		var vinfo: Dictionary = (voices_dict[vid] as Dictionary).duplicate(true)
		vinfo["voice_id"] = vid
		return vinfo
	return {}

func resolve_voice_file(line_dict: Dictionary) -> String:
	var direct := String(line_dict.get("voice_file", ""))
	if not direct.is_empty():
		return direct
	_ensure_voice_cast_loaded()
	var txt := String(line_dict.get("text", ""))
	var spk := String(line_dict.get("speaker", ""))
	# Search cutscenes and NPC tables by exact text match if caller omitted voice_file
	var cutscenes: Dictionary = _voice_cast_data.get("cutscenes", {}) as Dictionary
	for cid in cutscenes:
		var arr: Array = cutscenes[cid] as Array
		for entry in arr:
			if entry is Dictionary and String((entry as Dictionary).get("text", "")) == txt:
				return String((entry as Dictionary).get("voice_file", ""))
	var npcs: Dictionary = _voice_cast_data.get("npcs", {}) as Dictionary
	for nid in npcs:
		var nd: Dictionary = npcs[nid] as Dictionary
		if not spk.is_empty() and String(nd.get("speaker", "")) != spk:
			continue
		for k in ["openers", "followups", "standing_banner"]:
			var items: Array = nd.get(k, []) as Array
			for item in items:
				if item is Dictionary and String((item as Dictionary).get("text", "")) == txt:
					return String((item as Dictionary).get("voice_file", ""))
		var pw_map: Dictionary = nd.get("pathway_openers", {}) as Dictionary
		for pw in pw_map:
			var pitem: Dictionary = pw_map[pw] as Dictionary
			if String(pitem.get("text", "")) == txt:
				return String(pitem.get("voice_file", ""))
	return ""

func stop_voice() -> void:
	var am := _get_audio_manager()
	if am != null and am.has_method("stop_voice"):
		am.call("stop_voice")
	_last_used_audio_manager = false
	if _voice_player != null and is_instance_valid(_voice_player) and _voice_player.playing:
		_voice_player.stop()
	if not _is_headless_audio_disabled():
		DisplayServer.tts_stop()

func _is_voice_busy() -> bool:
	if _last_used_audio_manager:
		var am := _get_audio_manager()
		if am != null and am.has_method("is_voice_playing"):
			if bool(am.call("is_voice_playing")):
				return true
	if _voice_player != null and is_instance_valid(_voice_player) and _voice_player.playing:
		return true
	if not _is_headless_audio_disabled() and DisplayServer.tts_is_speaking():
		return true
	return false

func _process(delta: float) -> void:
	if not is_playing:
		return
	if visible_chars < float(active_full_text.length()):
		visible_chars = minf(float(active_full_text.length()), visible_chars + chars_per_sec * delta)
		typewriter_updated.emit(active_speaker, active_full_text.substr(0, int(visible_chars)), is_cutscene_active)
		if int(visible_chars) >= active_full_text.length():
			line_hold_timer = 0.75 if not active_voice_file.is_empty() else 2.8
	else:
		line_hold_timer -= delta
		if line_hold_timer <= 0.0 and not _is_voice_busy():
			_next_line()

func tick_ambient_whispers(delta: float, region_name: String, is_ui_open: bool) -> void:
	if not ambient_whispers_enabled or is_playing or is_ui_open:
		return
	whisper_cooldown -= delta
	if whisper_cooldown > 0.0:
		return
	whisper_cooldown = randf_range(18.0, 30.0)
	_ensure_voice_cast_loaded()

	var whispers_map: Dictionary = _voice_cast_data.get("whispers_by_biome", {}) as Dictionary
	var region_pool: Array = whispers_map.get(region_name, whispers_map.get("Dawnlight Hub Plaza", [])) as Array
	var full_whisper := ""
	var whisper_file := ""
	var whisper_vid := "whisper_a"

	if not region_pool.is_empty():
		var picked: Dictionary = region_pool[randi() % region_pool.size()] as Dictionary
		full_whisper = String(picked.get("text", ""))
		whisper_file = String(picked.get("voice_file", ""))
		whisper_vid = String(picked.get("voice_id", "whisper_a"))
	else:
		var opener: String = WHISPER_OPENERS[randi() % WHISPER_OPENERS.size()]
		var pool: Array = WHISPER_BIOME_RUMORS.get(region_name, WHISPER_BIOME_RUMORS["Dawnlight Hub Plaza"]) as Array
		var rumor: String = String(pool[randi() % pool.size()])
		var closer: String = WHISPER_CLOSERS[randi() % WHISPER_CLOSERS.size()]
		full_whisper = "%s %s %s" % [opener, rumor, closer]

	var side_label := "Whisper (Left)" if randf() < 0.5 else "Whisper (Right)"
	ambient_whisper_heard.emit(side_label, full_whisper)

	if not tts_enabled or ambient_volume <= 0.005:
		return
	if not whisper_file.is_empty() and not _is_voice_busy():
		var pitch_sc := clampf(voice_rate_scale, 0.85, 1.20)
		var w_db := -5.0 + linear_to_db(clampf(ambient_volume, 0.05, 1.0))
		_play_clip_on_bus(whisper_file, "Passing Whisper", whisper_vid, w_db, pitch_sc, _whisper_player, false)
	elif not _is_headless_audio_disabled() and not cached_voice_id.is_empty() and not DisplayServer.tts_is_speaking():
		var w_vol := clampi(int(roundf(ambient_volume * 65.0)), 0, 100)
		if w_vol > 0:
			var rand_pitch := randf_range(0.78, 1.28)
			var rand_rate := clampf(randf_range(0.86, 1.08) * voice_rate_scale, 0.5, 2.0)
			DisplayServer.tts_speak(full_whisper, cached_voice_id, w_vol, rand_pitch, rand_rate, 0, false)

func play_cutscene(cutscene_id: String) -> void:
	_ensure_voice_cast_loaded()
	var cutscenes: Dictionary = _voice_cast_data.get("cutscenes", {}) as Dictionary
	if cutscenes.has(cutscene_id):
		var raw_arr: Array = cutscenes[cutscene_id] as Array
		var lines: Array = []
		for item in raw_arr:
			if item is Dictionary:
				lines.append((item as Dictionary).duplicate(true))
		if not lines.is_empty():
			start_dialogue(cutscene_id, lines, true)
			return

	# Fallback if voice_cast.json is absent
	match cutscene_id:
		"prologue":
			start_dialogue("prologue", [
				{"speaker": "Chronicler", "text": "Before the first brass clock struck in Ironspire, the skies fractured into thirty silent Paths—each a crown, each a curse."},
				{"speaker": "Chronicler", "text": "Empires rose on steam and starlight, while ancient bloodlines weighed one another with wary eyes across every harbor and forge."},
				{"speaker": "Chronicler", "text": "You arrive with no Path carved into your soul, only your wits and your name. Seek a glowing Shrine, arm yourself, and march toward Tinkertown—for the Day has come."}
			], true)
		"awakening":
			start_dialogue("awakening", [
				{"speaker": "Shrine Whisper", "text": "A card turns in the unseen dark. The seal breaks—not by choice, but by destiny."},
				{"speaker": "Chronicler", "text": "Power now hums in your veins. Brew Sequence potions at the Ritual Cauldron, and carry your newly awakened flame east toward Tinkertown."}
			], true)
		"tinkertown_arrival":
			start_dialogue("tinkertown_arrival", [
				{"speaker": "Chronicler", "text": "Act II — The Gears of Tinkertown. Beneath towering copper pistons and whistling steam-pipes, the heart of the realm beats faster than any mortal pulse."},
				{"speaker": "Machinist Orin", "text": "Oi! New face by the Grand Gear-Spire! If you survived the road here, come speak with me—our Clockwork Conduit is bleeding astral sparks into the Ashlands!"}
			], true)

func start_dialogue(seq_id: String, lines: Array, cutscene: bool = false) -> void:
	if lines.is_empty():
		return
	stop_voice()
	current_sequence_id = seq_id
	is_cutscene_active = cutscene
	queue = []
	for item in lines:
		if item is Dictionary:
			var dup := (item as Dictionary).duplicate(true)
			if String(dup.get("voice_file", "")).is_empty():
				var resolved := resolve_voice_file(dup)
				if not resolved.is_empty():
					dup["voice_file"] = resolved
			queue.append(dup)
	if queue.is_empty():
		is_playing = false
		is_cutscene_active = false
		dialogue_state_changed.emit(false, false)
		return
	is_playing = true
	dialogue_state_changed.emit(true, is_cutscene_active)
	_next_line()

func advance_or_skip() -> void:
	if not is_playing:
		return
	if int(visible_chars) < active_full_text.length():
		visible_chars = float(active_full_text.length())
		typewriter_updated.emit(active_speaker, active_full_text, is_cutscene_active)
		line_hold_timer = 1.6
	else:
		stop_voice()
		_next_line()

func _next_line() -> void:
	if queue.is_empty():
		active_voice_file = ""
		is_playing = false
		is_cutscene_active = false
		dialogue_state_changed.emit(false, false)
		sequence_finished.emit(current_sequence_id)
		return
	var item: Dictionary = queue.pop_front() as Dictionary
	active_speaker = String(item.get("speaker", "Narrator"))
	active_full_text = String(item.get("text", ""))
	active_voice_file = String(item.get("voice_file", ""))
	var vid: String = String(item.get("voice_id", ""))
	visible_chars = 0.0
	line_hold_timer = 3.0
	line_started.emit(active_speaker, active_full_text, is_cutscene_active)
	typewriter_updated.emit(active_speaker, "", is_cutscene_active)
	_speak_line(active_speaker, active_full_text, active_voice_file, vid)

func _speak_line(speaker: String, text: String, voice_file: String = "", voice_id: String = "") -> void:
	if not tts_enabled or voice_volume <= 0.005:
		return
	var resolved_file := voice_file
	if resolved_file.is_empty():
		resolved_file = resolve_voice_file({"speaker": speaker, "text": text})
	if not resolved_file.is_empty():
		var pitch_sc := clampf(voice_rate_scale, 0.82, 1.25)
		var vol_db := 0.0
		if AudioServer.get_bus_index(&"Voice") == -1:
			vol_db = linear_to_db(maxf(0.001, voice_volume))
		_play_clip_on_bus(resolved_file, speaker, voice_id, vol_db, pitch_sc, _voice_player, true)
		return

	# Silent optional OS TTS fallback only when no pre-recorded OGG exists
	if _is_headless_audio_disabled():
		return
	var vol := clampi(int(roundf(voice_volume * 100.0)), 0, 100)
	if vol <= 0 or cached_voice_id.is_empty():
		return
	var prof: Dictionary = VOICE_PROFILES.get(speaker, {"pitch": 1.0, "rate": 1.0}) as Dictionary
	var pitch := float(prof["pitch"]) + randf_range(-0.04, 0.04)
	var rate := clampf((float(prof["rate"]) + randf_range(-0.03, 0.03)) * voice_rate_scale, 0.5, 2.0)
	DisplayServer.tts_speak(text, cached_voice_id, vol, pitch, rate, 0, true)

func _play_clip_on_bus(
	res_path: String,
	speaker: String,
	voice_id: String,
	vol_db: float,
	pitch_sc: float,
	fallback_player: AudioStreamPlayer,
	use_audio_manager: bool
) -> void:
	var stream := _load_ogg_stream(res_path)
	if stream == null:
		return
	voice_clip_started.emit(speaker, voice_id, res_path)
	if _is_headless_audio_disabled():
		return
	if use_audio_manager:
		var am := _get_audio_manager()
		if am != null and am.has_method("play_voice"):
			am.call("play_voice", stream, speaker, vol_db, pitch_sc, -4.0)
			_last_used_audio_manager = true
			return
	_last_used_audio_manager = false
	_ensure_local_players()
	if fallback_player != null and is_instance_valid(fallback_player):
		fallback_player.bus = &"Voice" if AudioServer.get_bus_index(&"Voice") != -1 else &"Master"
		fallback_player.stream = stream
		fallback_player.volume_db = vol_db
		fallback_player.pitch_scale = pitch_sc
		fallback_player.play()

func play_villain_taunt(species_name: String, world_pos: Vector3 = Vector3.ZERO) -> String:
	_ensure_voice_cast_loaded()
	var villains: Dictionary = _voice_cast_data.get("villains", {}) as Dictionary
	var lookup_key: String = species_name
	if not villains.has(lookup_key):
		var norm_key: String = species_name.strip_edges().replace(" ", "_")
		if villains.has(norm_key):
			lookup_key = norm_key
		else:
			var low_key: String = norm_key.to_lower()
			for vk in villains.keys():
				if String(vk).to_lower() == low_key:
					lookup_key = String(vk)
					break
	if not villains.has(lookup_key):
		return ""
	var pool: Array = villains[lookup_key] as Array
	if pool.is_empty():
		return ""
	var picked: Dictionary = pool[randi() % pool.size()] as Dictionary
	var res_path := String(picked.get("voice_file", ""))
	if res_path.is_empty():
		return ""
	var now_ms := Time.get_ticks_msec()
	if not tts_enabled or voice_volume <= 0.005 or (now_ms - _last_taunt_ms) < 5500:
		return res_path
	_last_taunt_ms = now_ms
	var spk := String(picked.get("speaker", species_name))
	var vid := String(picked.get("voice_id", ""))
	var stream := _load_ogg_stream(res_path)
	if stream == null:
		return res_path
	voice_clip_started.emit(spk, vid, res_path)
	if _is_headless_audio_disabled():
		return res_path
	var am := _get_audio_manager()
	if am != null:
		if world_pos != Vector3.ZERO and am.has_method("play_voice_3d"):
			am.call("play_voice_3d", stream, world_pos, spk, -1.0, 1.0)
			return res_path
		if am.has_method("play_voice"):
			am.call("play_voice", stream, spk, -1.0, 1.0, -3.0)
			return res_path
	_play_clip_on_bus(res_path, spk, vid, -1.0, 1.0, _bark_player, false)
	return res_path

func play_player_bark(category: String, gender: String = "male") -> String:
	_ensure_voice_cast_loaded()
	var g := gender.to_lower()
	var pv_key := "player_male"
	if g == "female" or g == "f":
		pv_key = "player_female"
	elif g == "neutral" or g == "nonbinary" or g == "non-binary":
		pv_key = "player_neutral"
	var barks: Dictionary = _voice_cast_data.get("player_barks", {}) as Dictionary
	var pv_dict: Dictionary = barks.get(pv_key, {}) as Dictionary
	var pool: Array = pv_dict.get(category, []) as Array
	if pool.is_empty():
		return ""
	var picked: Dictionary = pool[randi() % pool.size()] as Dictionary
	var res_path := String(picked.get("voice_file", ""))
	if res_path.is_empty():
		return ""
	var now_ms := Time.get_ticks_msec()
	if not tts_enabled or voice_volume <= 0.005 or (now_ms - _last_bark_ms) < 1200:
		return res_path
	_last_bark_ms = now_ms
	var spk := String(picked.get("speaker", "Player"))
	var vid := String(picked.get("voice_id", pv_key))
	_play_clip_on_bus(res_path, spk, vid, -2.0, clampf(voice_rate_scale, 0.88, 1.18), _bark_player, false)
	return res_path

func _pick(arr: Array) -> String:
	return String(arr[randi() % arr.size()])

func _favor_tier_from_label(favor_label: String) -> String:
	var low := favor_label.to_lower()
	if low.begins_with("honored"):
		return "honored"
	if low.begins_with("favored"):
		return "favored"
	if low.begins_with("wary"):
		return "wary"
	if low.begins_with("distrusted"):
		return "distrusted"
	return "neutral"

func build_npc_dialogue(npc_id: String, race_name: String, favor_label: String, neutral_banner: bool, pathway: String) -> Array:
	_ensure_voice_cast_loaded()
	var standing_note := _pick([
		"I see you fly the Neutral Banner—smart. Here, gold weighs the same for every bloodline.",
		"Under the Neutral Banner, old grudges stay outside my door. Fair terms only."
	]) if neutral_banner else _pick([
		"Word around the plaza puts %s at [%s] standing today." % [race_name, favor_label],
		"The winds of favor hold %s at [%s] right now—mind how merchants weigh your coin." % [race_name, favor_label]
	])

	var npcs_map: Dictionary = _voice_cast_data.get("npcs", {}) as Dictionary
	var lookup_id := npc_id if npcs_map.has(npc_id) else "townsfolk"
	if npcs_map.has(lookup_id):
		var nd: Dictionary = npcs_map[lookup_id] as Dictionary
		var spk: String = String(nd.get("speaker", "Townsfolk"))
		var vid: String = String(nd.get("voice_id", lookup_id))
		var out: Array = []

		# Opener (Alchemist Vesper supports pathway-specific voiced greetings)
		if lookup_id == "npc_alchemist":
			var pw_openers: Dictionary = nd.get("pathway_openers", {}) as Dictionary
			var openers: Array = nd.get("openers", []) as Array
			var use_pw := openers.is_empty() or (randi() % 2 == 0)
			if use_pw and not pw_openers.is_empty():
				var pw_key := pathway if pw_openers.has(pathway) else "Unawakened Mortal"
				var pw_entry: Dictionary = pw_openers.get(pw_key, {}) as Dictionary
				out.append({
					"speaker": spk,
					"voice_id": vid,
					"text": String(pw_entry.get("text", "Ah, an Unawakened soul... I can smell starlight and iron on your coat.")),
					"voice_file": String(pw_entry.get("voice_file", "")),
				})
			elif not openers.is_empty():
				var op_e: Dictionary = openers[randi() % openers.size()] as Dictionary
				out.append({
					"speaker": spk,
					"voice_id": vid,
					"text": String(op_e.get("text", "")),
					"voice_file": String(op_e.get("voice_file", "")),
				})
		else:
			var openers: Array = nd.get("openers", []) as Array
			if not openers.is_empty():
				var op_e: Dictionary = openers[randi() % openers.size()] as Dictionary
				out.append({
					"speaker": spk,
					"voice_id": vid,
					"text": String(op_e.get("text", "")),
					"voice_file": String(op_e.get("voice_file", "")),
				})

		# Standing reaction line (resolved cleanly to pre-recorded banner or favorability tier file)
		var banner_arr: Array = nd.get("standing_banner", []) as Array
		var tiers_dict: Dictionary = nd.get("standing_tiers", {}) as Dictionary
		if neutral_banner and not banner_arr.is_empty():
			var b_e: Dictionary = banner_arr[randi() % banner_arr.size()] as Dictionary
			out.append({
				"speaker": spk,
				"voice_id": vid,
				"text": String(b_e.get("text", standing_note)),
				"voice_file": String(b_e.get("voice_file", "")),
			})
		elif not tiers_dict.is_empty():
			var tier_key := _favor_tier_from_label(favor_label)
			var t_e: Dictionary = tiers_dict.get(tier_key, tiers_dict.get("neutral", {})) as Dictionary
			out.append({
				"speaker": spk,
				"voice_id": vid,
				"text": "Word around the plaza puts %s at [%s] standing today." % [race_name, favor_label],
				"voice_file": String(t_e.get("voice_file", "")),
			})

		# Follow-up line(s)
		var followups: Array = nd.get("followups", []) as Array
		for fitem in followups:
			if fitem is Dictionary:
				var f_e := fitem as Dictionary
				out.append({
					"speaker": spk,
					"voice_id": vid,
					"text": String(f_e.get("text", "")),
					"voice_file": String(f_e.get("voice_file", "")),
				})

		if not out.is_empty():
			return out

	# Fallback if voice_cast.json is missing
	return [{"speaker": "Townsfolk", "text": "May the Tarot cards favor your road today. " + standing_note}]
