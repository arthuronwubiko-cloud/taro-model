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
signal player_voice_profile_changed(profile_id: String)
signal custom_voice_pack_changed(pack_name: String)

const VOICE_CAST_PATH := "res://data/voice_cast.json"
const CUSTOM_VOICES_ROOT := "user://custom_voices"
const DEFAULT_CUSTOM_PACK := "my_voice"
const CUSTOM_VOICE_README_NAME := "README.txt"
const PLAYER_VOICE_PROFILE_ORDER: Array[String] = [
	"heroic_baritone",
	"spirited_alto",
	"seasoned_veteran",
	"swift_rogue",
	"arcane_mystic",
	"custom_user",
]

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
	"Student Kaelen Vance":   {"voice_id": "npc_orin",          "pitch": 1.02, "rate": 1.06},
	"Student Sera Lin":       {"voice_id": "npc_sylva",         "pitch": 1.04, "rate": 1.00},
	"Professor Rowan Halstead":{"voice_id": "npc_constable",    "pitch": 0.94, "rate": 0.96},
	"Rival Vex Marrow":       {"voice_id": "npc_vane",          "pitch": 0.98, "rate": 1.08},
	"Quartermaster Elena Cross":{"voice_id": "npc_isolde",      "pitch": 0.99, "rate": 1.01},
	"Guildmaster Voss":       {"voice_id": "npc_forgemaster",   "pitch": 0.91, "rate": 0.97},
	"Guild Receptionist":     {"voice_id": "npc_merchant",      "pitch": 1.06, "rate": 1.04},
	"Academy Prefect":        {"voice_id": "npc_archivist",     "pitch": 1.01, "rate": 1.02},
	"Cloister Duelist":       {"voice_id": "npc_orin",          "pitch": 1.00, "rate": 1.05},
	"Library Scholar":        {"voice_id": "npc_archivist",     "pitch": 0.99, "rate": 0.95},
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
var ambient_npc_chatter_enabled: bool = false
var ambient_whispers_enabled: bool = false
var prefer_real_human_voices: bool = true
var player_voice_profile: String = "heroic_baritone"
var player_voice_pitch: float = 1.0:
	set(val):
		player_voice_pitch = clampf(val, 0.80, 1.25)
var custom_voice_pack: String = DEFAULT_CUSTOM_PACK
var voice_rate_scale: float = 1.0
var subtitles_enabled: bool = true
var cached_voice_id: String = ""
var whisper_cooldown: float = 18.0
var voice_hint: String = "" # Always empty; pre-recorded OGG voices require zero OS packages.

var _voice_cast_data: Dictionary = {}
var _cast_loaded: bool = false
var _stream_cache: Dictionary = {}
var _custom_stream_cache: Dictionary = {}
var _voice_player: AudioStreamPlayer = null
var _whisper_player: AudioStreamPlayer = null
var _bark_player: AudioStreamPlayer = null
var _npc_interact_player: AudioStreamPlayer = null
var _last_bark_ms: int = -10000
var _last_taunt_ms: int = -10000
var _last_npc_interact_ms: int = -10000
var _last_used_audio_manager: bool = false
var lore_chronicle: LoreChronicleSystem = null

func get_lore_chronicle() -> LoreChronicleSystem:
	if lore_chronicle != null and is_instance_valid(lore_chronicle):
		return lore_chronicle
	var par := get_parent()
	if par != null:
		var story_node := par.get_node_or_null("StoryAndFactionSystem")
		if story_node != null and story_node.has_method("_ensure_lore_chronicle"):
			lore_chronicle = story_node.call("_ensure_lore_chronicle") as LoreChronicleSystem
			if lore_chronicle != null and is_instance_valid(lore_chronicle):
				return lore_chronicle
	lore_chronicle = LoreChronicleSystem.new()
	lore_chronicle.name = "LoreChronicleSystem"
	add_child(lore_chronicle)
	return lore_chronicle

func _is_headless_audio_disabled() -> bool:
	return AudioManager.is_headless_audio()

func _tts_ready() -> bool:
	return AudioManager.tts_available()

func _enter_tree() -> void:
	_ensure_local_players()

func _ready() -> void:
	_ensure_voice_cast_loaded()
	_ensure_local_players()
	ensure_custom_voices_dir()
	if _is_headless_audio_disabled():
		cached_voice_id = ""
		return
	# Silent optional OS TTS fallback only when an unscripted runtime line has no OGG file
	if not _tts_ready():
		cached_voice_id = ""
		return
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
	if _npc_interact_player == null or not is_instance_valid(_npc_interact_player):
		_npc_interact_player = AudioStreamPlayer.new()
		_npc_interact_player.name = "NpcInteractionVoicePlayer"
		_npc_interact_player.bus = target_bus
		add_child(_npc_interact_player)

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
	if _tts_ready():
		DisplayServer.tts_stop()

func _is_voice_busy() -> bool:
	if _last_used_audio_manager:
		var am := _get_audio_manager()
		if am != null and am.has_method("is_voice_playing"):
			if bool(am.call("is_voice_playing")):
				return true
	if _voice_player != null and is_instance_valid(_voice_player) and _voice_player.playing:
		return true
	if _tts_ready() and DisplayServer.tts_is_speaking():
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
	if not ambient_npc_chatter_enabled or not ambient_whispers_enabled or is_playing or is_ui_open:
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
	elif _tts_ready() and not cached_voice_id.is_empty() and not DisplayServer.tts_is_speaking():
		var w_vol := clampi(int(roundf(ambient_volume * 65.0)), 0, 100)
		if w_vol > 0:
			var rand_pitch := randf_range(0.78, 1.28)
			var rand_rate := clampf(randf_range(0.86, 1.08) * voice_rate_scale, 0.5, 2.0)
			DisplayServer.tts_speak(full_whisper, cached_voice_id, w_vol, rand_pitch, rand_rate, 0, false)

const PROLOGUE_SAGA_BEATS: Array[String] = [
	"Twenty-seven Volumes turn beneath the Fifth Epoch sky, and every Sequence exacts its bill in blood or sanity—yet tonight, Dawnlight Town's morning bell rings over Dawnspire Arcane Academy for a late-entry transfer holding an Unwritten Card.",
	"Register your blade at the Taros Adventurers' Guildhall, master the Acting Discipline alongside classmates who will not all survive winter, and keep your eyes off the wax seals hidden behind Blackthorn Watch-House.",
	"Across six Volumes from Dawnspire's cloisters to Odyssey Sanctuary's cracking seal, remember one quiet warning: if a smiling stranger in a silver monocle asks what year the bells stopped ringing, never give him your name—for the Day has come."
]

func play_intro_narration() -> void:
	play_cutscene("prologue")

func play_cutscene(cutscene_id: String) -> void:
	_ensure_voice_cast_loaded()
	var cutscenes: Dictionary = _voice_cast_data.get("cutscenes", {}) as Dictionary
	if cutscenes.has(cutscene_id):
		var raw_arr: Array = cutscenes[cutscene_id] as Array
		var lines: Array = []
		for i in range(raw_arr.size()):
			var item: Variant = raw_arr[i]
			if item is Dictionary:
				var dup := (item as Dictionary).duplicate(true)
				if cutscene_id == "prologue" and i < PROLOGUE_SAGA_BEATS.size():
					dup["text"] = PROLOGUE_SAGA_BEATS[i]
				lines.append(dup)
		if not lines.is_empty():
			start_dialogue(cutscene_id, lines, true)
			return

	# Fallback if voice_cast.json is absent
	match cutscene_id:
		"prologue":
			start_dialogue("prologue", [
				{"speaker": "Chronicler", "text": PROLOGUE_SAGA_BEATS[0]},
				{"speaker": "Chronicler", "text": PROLOGUE_SAGA_BEATS[1]},
				{"speaker": "Chronicler", "text": PROLOGUE_SAGA_BEATS[2]}
			], true)
		"awakening":
			start_dialogue("awakening", [
				{"speaker": "Shrine Whisper", "text": "The Unwritten Card turns in the dark. Act the Sequence cleanly—or let the remnant wear your face."},
				{"speaker": "Chronicler", "text": "Power now hums in your veins. Brew Sequence potions at the Ritual Cauldron, take your Guildhall tag, and step out of Dawnlight Town when you are ready."}
			], true)
		"tinkertown_arrival":
			start_dialogue("tinkertown_arrival", [
				{"speaker": "Chronicler", "text": "Volume IV — The Faceless Gears of Ironspire. Beneath the Cathedral of the Brass & Steam, the Grand Gear-Spire beats like a stolen heart."},
				{"speaker": "Machinist Orin", "text": "Oi! Transfer from Dawnspire! If you survived the Brass Border, get over here—someone's buying every cracked astrolabe in Tinkertown in Fourth-Epoch gold!"}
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
	if not _tts_ready() or cached_voice_id.is_empty():
		return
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
	var norm_key: String = species_name.strip_edges().replace(" ", "_")
	var villains: Dictionary = {}
	if prefer_real_human_voices:
		villains = _voice_cast_data.get("real_human_villains", {}) as Dictionary
	var lookup_key: String = _resolve_case_insensitive_key(villains, species_name, norm_key)
	if lookup_key.is_empty():
		villains = _voice_cast_data.get("villains", {}) as Dictionary
		lookup_key = _resolve_case_insensitive_key(villains, species_name, norm_key)
	if lookup_key.is_empty():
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
	var pitch_sc := clampf(float(picked.get("pitch", 1.0)), 0.65, 1.35)
	var stream := _load_ogg_stream(res_path)
	if stream == null:
		return res_path
	voice_clip_started.emit(spk, vid, res_path)
	if _is_headless_audio_disabled():
		return res_path
	var am := _get_audio_manager()
	if am != null:
		if world_pos != Vector3.ZERO and am.has_method("play_voice_3d"):
			am.call("play_voice_3d", stream, world_pos, spk, -1.0, pitch_sc)
			return res_path
		if am.has_method("play_voice"):
			am.call("play_voice", stream, spk, -1.0, pitch_sc, -3.0)
			return res_path
	_play_clip_on_bus(res_path, spk, vid, -1.0, pitch_sc, _bark_player, false)
	return res_path

func _resolve_case_insensitive_key(dict: Dictionary, raw_key: String, norm_key: String) -> String:
	if dict.is_empty():
		return ""
	if dict.has(raw_key):
		return raw_key
	if dict.has(norm_key):
		return norm_key
	var low_raw := raw_key.to_lower()
	var low_norm := norm_key.to_lower()
	for k in dict.keys():
		var ks := String(k)
		var kl := ks.to_lower()
		if kl == low_raw or kl == low_norm:
			return ks
	return ""

func _normalize_bark_category(category: String) -> String:
	var c := category.strip_edges().to_lower()
	match c:
		"attack_light", "light_attack", "slash", "swing":
			return "attack"
		"attack_heavy", "heavy_attack", "smash", "charge":
			return "heavy"
		"roll", "dash", "jump", "evade":
			return "dodge"
		"block", "deflect":
			return "parry"
		"damage", "hit", "damaged":
			return "hurt"
		"greet", "hello":
			return "greeting"
		"win", "triumph", "cheer":
			return "victory"
		_:
			return c

func get_player_voice_profiles() -> Array[Dictionary]:
	_ensure_voice_cast_loaded()
	var profs: Dictionary = _voice_cast_data.get("real_human_profiles", {}) as Dictionary
	var out: Array[Dictionary] = []
	for pid in PLAYER_VOICE_PROFILE_ORDER:
		if profs.has(pid):
			var pd := (profs[pid] as Dictionary).duplicate(true)
			pd["id"] = pid
			out.append(pd)
		elif pid == "custom_user":
			out.append({
				"id": "custom_user",
				"label": "Custom Voice (Your Own Files)",
				"description": "Drop your own .ogg or .wav recordings into user://custom_voices/<pack>/",
				"gender_hint": "neutral",
				"is_custom": true,
				"source": "user://custom_voices/",
				"default_pitch": 1.0,
			})
	return out

func get_player_voice_profile() -> String:
	return player_voice_profile

func set_player_voice_profile(id: String) -> bool:
	var norm := id.strip_edges().to_lower()
	if not PLAYER_VOICE_PROFILE_ORDER.has(norm):
		return false
	player_voice_profile = norm
	player_voice_profile_changed.emit(player_voice_profile)
	return true

func preview_player_voice(profile_id: String = "") -> String:
	var pid := profile_id.strip_edges().to_lower()
	if pid.is_empty():
		pid = player_voice_profile
	if not PLAYER_VOICE_PROFILE_ORDER.has(pid):
		pid = player_voice_profile
	if pid == "custom_user":
		return preview_custom_voice(custom_voice_pack)
	var prev_ms := _last_bark_ms
	_last_bark_ms = -100000
	var path := _play_profile_bark(pid, "greeting", -1.0)
	if path.is_empty():
		path = _play_profile_bark(pid, "attack", -1.0)
	if path.is_empty():
		_last_bark_ms = prev_ms
	return path

func get_custom_voices_dir_path() -> String:
	ensure_custom_voices_dir()
	return ProjectSettings.globalize_path(CUSTOM_VOICES_ROOT)

func ensure_custom_voices_dir() -> void:
	var default_pack_dir := CUSTOM_VOICES_ROOT.path_join(DEFAULT_CUSTOM_PACK)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(default_pack_dir))
	var readme_path := default_pack_dir.path_join(CUSTOM_VOICE_README_NAME)
	if not FileAccess.file_exists(readme_path):
		var f := FileAccess.open(readme_path, FileAccess.WRITE)
		if f != null:
			f.store_string(
				"Custom Player Voice Pack - Legends of the Taros\n" +
				"=================================================\n\n" +
				"Drop your own .ogg or .wav recordings into this folder (or create a new\n" +
				"subfolder inside custom_voices/ to add multiple packs).\n\n" +
				"Supported file names (either .ogg or .wav, lowercase):\n" +
				"  attack_1.wav / attack_1.ogg     (Light attack; optional attack_2, attack_3)\n" +
				"  heavy_1.wav  / heavy_1.ogg      (Heavy attack / skill cast)\n" +
				"  dodge_1.wav  / dodge_1.ogg      (Dodge roll / jump)\n" +
				"  parry_1.wav  / parry_1.ogg      (Parry / block; optional)\n" +
				"  hurt_1.wav   / hurt_1.ogg       (Taking damage)\n" +
				"  greeting_1.wav / greeting_1.ogg (Greeting / voice preview)\n" +
				"  victory_1.wav / victory_1.ogg   (Victory / level-up cheer)\n\n" +
				"Any missing clip automatically falls back to the Heroic Baritone real-human voice.\n" +
				"In-game: open Settings -> Audio -> Custom Voices and click [Rescan].\n"
			)
			f.close()

func scan_custom_voice_packs() -> Array[String]:
	ensure_custom_voices_dir()
	var packs: Array[String] = []
	var da := DirAccess.open(CUSTOM_VOICES_ROOT)
	if da == null:
		return [DEFAULT_CUSTOM_PACK]
	da.list_dir_begin()
	var entry := da.get_next()
	while not entry.is_empty():
		if da.current_is_dir() and not entry.begins_with("."):
			packs.append(entry)
		entry = da.get_next()
	da.list_dir_end()
	packs.sort()
	if not packs.has(DEFAULT_CUSTOM_PACK):
		packs.push_front(DEFAULT_CUSTOM_PACK)
	return packs

func get_custom_voice_pack() -> String:
	return custom_voice_pack

func set_custom_voice_pack(pack_name: String) -> bool:
	var cleaned := pack_name.strip_edges()
	if cleaned.is_empty() or cleaned.contains("..") or cleaned.contains("/") or cleaned.contains("\\"):
		return false
	custom_voice_pack = cleaned
	_custom_stream_cache.clear()
	custom_voice_pack_changed.emit(custom_voice_pack)
	return true

func preview_custom_voice(pack_name: String = "") -> String:
	var pk := pack_name.strip_edges()
	if pk.is_empty():
		pk = custom_voice_pack
	for cat in ["greeting", "victory", "attack", "heavy", "dodge", "hurt"]:
		var files := _list_custom_pack_clips(pk, cat)
		if not files.is_empty():
			var fp: String = files[0]
			var stream := load_custom_audio_stream(fp)
			if stream != null:
				voice_clip_started.emit("Player (Custom)", "custom_user", fp)
				if not _is_headless_audio_disabled() and tts_enabled and voice_volume > 0.005:
					_ensure_local_players()
					if _bark_player != null and is_instance_valid(_bark_player):
						_bark_player.bus = &"Voice" if AudioServer.get_bus_index(&"Voice") != -1 else &"Master"
						_bark_player.stream = stream
						_bark_player.volume_db = -2.0
						_bark_player.pitch_scale = clampf(player_voice_pitch * voice_rate_scale, 0.80, 1.25)
						_bark_player.play()
				return fp
	# Fallback to heroic_baritone so preview always sounds responsive
	var prev_ms := _last_bark_ms
	_last_bark_ms = -100000
	var fb := _play_profile_bark("heroic_baritone", "greeting", -1.0)
	if fb.is_empty():
		_last_bark_ms = prev_ms
	return fb

func _list_custom_pack_clips(pack_name: String, category: String) -> Array[String]:
	var out: Array[String] = []
	var pack_dir := CUSTOM_VOICES_ROOT.path_join(pack_name)
	var da := DirAccess.open(pack_dir)
	if da == null:
		return out
	var norm_cat := _normalize_bark_category(category)
	var prefixes: Array[String] = [norm_cat]
	if norm_cat == "attack":
		prefixes.append("attack_light")
	elif norm_cat == "heavy":
		prefixes.append("attack_heavy")
	da.list_dir_begin()
	var fn := da.get_next()
	while not fn.is_empty():
		if not da.current_is_dir():
			var low := fn.to_lower()
			if low.ends_with(".ogg") or low.ends_with(".wav"):
				var base := low.get_basename()
				for pfx in prefixes:
					if base == pfx or base.begins_with(pfx + "_"):
						out.append(pack_dir.path_join(fn))
						break
		fn = da.get_next()
	da.list_dir_end()
	out.sort()
	return out

func load_custom_audio_stream(file_path: String) -> AudioStream:
	if file_path.is_empty():
		return null
	if _custom_stream_cache.has(file_path):
		return _custom_stream_cache[file_path] as AudioStream
	var abs_path := ProjectSettings.globalize_path(file_path) if (file_path.begins_with("user://") or file_path.begins_with("res://")) else file_path
	if not FileAccess.file_exists(abs_path):
		return null
	var low := abs_path.to_lower()
	var stream: AudioStream = null
	if low.ends_with(".ogg"):
		stream = AudioStreamOggVorbis.load_from_file(abs_path)
	elif low.ends_with(".wav"):
		stream = _load_wav_from_file(abs_path)
	if stream != null:
		_custom_stream_cache[file_path] = stream
	return stream

func _load_wav_from_file(abs_path: String) -> AudioStreamWAV:
	var f := FileAccess.open(abs_path, FileAccess.READ)
	if f == null:
		return null
	var raw := f.get_buffer(f.get_length())
	f.close()
	if raw.size() < 44:
		return null
	if raw.slice(0, 4).get_string_from_ascii() != "RIFF" or raw.slice(8, 12).get_string_from_ascii() != "WAVE":
		return null
	var offset := 12
	var audio_format := 1
	var channels := 1
	var sample_rate := 44100
	var bits_per_sample := 16
	var pcm_data := PackedByteArray()
	while offset + 8 <= raw.size():
		var chunk_id := raw.slice(offset, offset + 4).get_string_from_ascii()
		var chunk_size := raw.decode_u32(offset + 4)
		var data_start := offset + 8
		var data_end := mini(raw.size(), data_start + int(chunk_size))
		if chunk_id == "fmt " and chunk_size >= 16 and data_end <= raw.size():
			audio_format = raw.decode_u16(data_start)
			channels = maxi(1, int(raw.decode_u16(data_start + 2)))
			sample_rate = maxi(4000, int(raw.decode_u32(data_start + 4)))
			bits_per_sample = int(raw.decode_u16(data_start + 14))
		elif chunk_id == "data":
			pcm_data = raw.slice(data_start, data_end)
		offset = data_start + int(chunk_size) + (int(chunk_size) & 1)
	if pcm_data.is_empty():
		return null
	var wav := AudioStreamWAV.new()
	wav.mix_rate = sample_rate
	wav.stereo = channels >= 2
	if audio_format == 1 and bits_per_sample == 8:
		wav.format = AudioStreamWAV.FORMAT_8_BITS
		# Convert unsigned 8-bit PCM to signed 8-bit expected by Godot AudioStreamWAV
		var signed_buf := PackedByteArray()
		signed_buf.resize(pcm_data.size())
		for i in range(pcm_data.size()):
			signed_buf[i] = (int(pcm_data[i]) - 128) & 0xFF
		wav.data = signed_buf
	elif audio_format == 1 and bits_per_sample == 16:
		wav.format = AudioStreamWAV.FORMAT_16_BITS
		wav.data = pcm_data
	elif audio_format == 1 and bits_per_sample == 24:
		# Down-convert 24-bit signed PCM -> 16-bit signed PCM
		var samples := pcm_data.size() / 3
		var out16 := PackedByteArray()
		out16.resize(samples * 2)
		for i in range(samples):
			out16[i * 2] = pcm_data[i * 3 + 1]
			out16[i * 2 + 1] = pcm_data[i * 3 + 2]
		wav.format = AudioStreamWAV.FORMAT_16_BITS
		wav.data = out16
	elif audio_format == 3 and bits_per_sample == 32:
		# Convert 32-bit IEEE float PCM -> 16-bit signed PCM
		var samples := pcm_data.size() / 4
		var out16 := PackedByteArray()
		out16.resize(samples * 2)
		for i in range(samples):
			var fl := clampf(pcm_data.decode_float(i * 4), -1.0, 1.0)
			out16.encode_s16(i * 2, int(roundf(fl * 32767.0)))
		wav.format = AudioStreamWAV.FORMAT_16_BITS
		wav.data = out16
	else:
		return null
	return wav

func _play_profile_bark(profile_id: String, category: String, vol_db: float = -2.0) -> String:
	_ensure_voice_cast_loaded()
	var norm_cat := _normalize_bark_category(category)
	var now_ms := Time.get_ticks_msec()

	# Custom user voice pack lookup first
	if profile_id == "custom_user":
		var custom_files := _list_custom_pack_clips(custom_voice_pack, norm_cat)
		if not custom_files.is_empty():
			var cpath: String = custom_files[randi() % custom_files.size()]
			if not tts_enabled or voice_volume <= 0.005 or (now_ms - _last_bark_ms) < 900:
				return cpath
			_last_bark_ms = now_ms
			var cstream := load_custom_audio_stream(cpath)
			if cstream != null:
				voice_clip_started.emit("Player (Custom)", "custom_user", cpath)
				if not _is_headless_audio_disabled():
					_ensure_local_players()
					if _bark_player != null and is_instance_valid(_bark_player):
						_bark_player.bus = &"Voice" if AudioServer.get_bus_index(&"Voice") != -1 else &"Master"
						_bark_player.stream = cstream
						_bark_player.volume_db = vol_db
						_bark_player.pitch_scale = clampf(player_voice_pitch * voice_rate_scale, 0.80, 1.25)
						_bark_player.play()
				return cpath
		# Fallback to heroic_baritone for any unrecorded custom slot
		profile_id = "heroic_baritone"

	var profs: Dictionary = _voice_cast_data.get("real_human_profiles", {}) as Dictionary
	var pd: Dictionary = profs.get(profile_id, profs.get("heroic_baritone", {})) as Dictionary
	var clips_map: Dictionary = pd.get("clips", {}) as Dictionary
	var pool: Array = clips_map.get(norm_cat, clips_map.get(category, [])) as Array
	if pool.is_empty():
		return ""
	var res_path := String(pool[randi() % pool.size()])
	if res_path.is_empty():
		return ""
	if not tts_enabled or voice_volume <= 0.005 or (now_ms - _last_bark_ms) < 900:
		return res_path
	_last_bark_ms = now_ms
	var def_pitch := float(pd.get("default_pitch", 1.0))
	var pitch_sc := clampf(def_pitch * player_voice_pitch * voice_rate_scale, 0.78, 1.28)
	var spk := String(pd.get("label", "Player"))
	_play_clip_on_bus(res_path, spk, profile_id, vol_db, pitch_sc, _bark_player, false)
	return res_path

func play_player_bark(category: String, gender: String = "") -> String:
	_ensure_voice_cast_loaded()
	if prefer_real_human_voices:
		var prof_id := player_voice_profile
		# Legacy callers specifying gender explicitly only override when user kept default profile
		if not gender.is_empty() and prof_id == "heroic_baritone":
			var g := gender.to_lower()
			if g == "female" or g == "f":
				prof_id = "spirited_alto"
			elif g == "neutral" or g == "nonbinary" or g == "non-binary":
				prof_id = "arcane_mystic"
		var rh_path := _play_profile_bark(prof_id, category, -2.0)
		if not rh_path.is_empty():
			return rh_path

	var g2 := gender.to_lower()
	var pv_key := "player_male"
	if g2 == "female" or g2 == "f":
		pv_key = "player_female"
	elif g2 == "neutral" or g2 == "nonbinary" or g2 == "non-binary":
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
	_play_clip_on_bus(res_path, spk, vid, -2.0, clampf(player_voice_pitch * voice_rate_scale, 0.80, 1.25), _bark_player, false)
	return res_path

func play_npc_interaction_voice(npc_id: String, role_or_profession: String = "", event_type: String = "greet") -> String:
	## Interaction-only distinct NPC/trader voice feedback.
	## Fires ONLY when the player explicitly greets, trades, or triggers theft.
	_ensure_voice_cast_loaded()
	var ev := event_type.strip_edges().to_lower()
	if ev in ["buy", "sell", "barter", "purchase", "thanks"]:
		ev = "trade"
	elif ev in ["steal", "angry", "catch", "caught", "refuse", "warn"]:
		ev = "theft"
	elif ev not in ["greet", "trade", "theft"]:
		ev = "greet"

	var named_map: Dictionary = _voice_cast_data.get("npc_interaction_voices", {}) as Dictionary
	var prof_map: Dictionary = _voice_cast_data.get("profession_interaction_voices", {}) as Dictionary
	var entry: Dictionary = {}
	if not npc_id.is_empty() and named_map.has(npc_id):
		entry = named_map[npc_id] as Dictionary
	elif not role_or_profession.is_empty():
		var rk := _resolve_case_insensitive_key(prof_map, role_or_profession, role_or_profession.replace(" ", "_"))
		if not rk.is_empty():
			entry = prof_map[rk] as Dictionary
	if entry.is_empty():
		entry = prof_map.get("Default", named_map.get("townsfolk", {})) as Dictionary
	if entry.is_empty():
		return ""
	var pool: Array = entry.get(ev, entry.get("greet", [])) as Array
	if pool.is_empty():
		return ""
	var res_path := String(pool[randi() % pool.size()])
	if res_path.is_empty():
		return ""
	var now_ms := Time.get_ticks_msec()
	if not tts_enabled or voice_volume <= 0.005 or (now_ms - _last_npc_interact_ms) < 250:
		return res_path
	_last_npc_interact_ms = now_ms
	var base_pitch := float(entry.get("pitch", 1.0))
	# Deterministic subtle pitch offset for unnamed/dynamic NPCs so each trader sounds distinct
	if not npc_id.is_empty() and not named_map.has(npc_id):
		var h := absi(npc_id.hash()) % 9
		base_pitch += (float(h) - 4.0) * 0.02
	var pitch_sc := clampf(base_pitch, 0.78, 1.24)
	var spk := npc_id if not npc_id.is_empty() else (role_or_profession if not role_or_profession.is_empty() else "Merchant")
	var vid := String(entry.get("profile", "npc_merchant"))
	_play_clip_on_bus(res_path, spk, vid, -1.5, pitch_sc, _npc_interact_player, false)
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

func get_npc_foreshadowing_dialogue(npc_id: String, current_volume: int = 1, profession: String = "") -> Dictionary:
	## Interaction-only brief foreshadowing line lookup; unlocks Vol. VII/VIII/XI clues in LoreChronicleSystem.
	return get_lore_chronicle().get_npc_foreshadowing_line(npc_id, current_volume, profession)

func build_npc_dialogue(npc_id: String, race_name: String, favor_label: String, neutral_banner: bool, pathway: String, current_volume: int = 1) -> Array:
	_ensure_voice_cast_loaded()
	var standing_note := _pick([
		"I see you fly the Neutral Banner—smart. Here, gold weighs the same for every bloodline.",
		"Under the Neutral Banner, old grudges stay outside my door. Fair terms only."
	]) if neutral_banner else _pick([
		"Word around the plaza puts %s at [%s] standing today." % [race_name, favor_label],
		"The winds of favor hold %s at [%s] right now—mind how merchants weigh your coin." % [race_name, favor_label]
	])

	var clue_info := get_npc_foreshadowing_dialogue(npc_id, current_volume)
	var npcs_map: Dictionary = _voice_cast_data.get("npcs", {}) as Dictionary
	var lookup_id := npc_id if npcs_map.has(npc_id) else "townsfolk"
	if npcs_map.has(lookup_id):
		var nd: Dictionary = npcs_map[lookup_id] as Dictionary
		var spk: String = String(nd.get("speaker", "Townsfolk"))
		if lookup_id == "townsfolk" and not clue_info.is_empty() and not String(clue_info.get("speaker", "")).is_empty():
			spk = String(clue_info.get("speaker", spk))
		var vid: String = String(nd.get("voice_id", lookup_id))
		var out: Array = []
		var fallback_ogg: String = ""

		# Opener (Alchemist Vesper supports pathway-specific voiced greetings)
		if lookup_id == "npc_alchemist":
			var pw_openers: Dictionary = nd.get("pathway_openers", {}) as Dictionary
			var openers: Array = nd.get("openers", []) as Array
			var use_pw := openers.is_empty() or (randi() % 2 == 0)
			if use_pw and not pw_openers.is_empty():
				var pw_key := pathway if pw_openers.has(pathway) else "Unawakened Mortal"
				var pw_entry: Dictionary = pw_openers.get(pw_key, {}) as Dictionary
				fallback_ogg = String(pw_entry.get("voice_file", ""))
				out.append({
					"speaker": spk,
					"voice_id": vid,
					"text": String(pw_entry.get("text", "Ah, an Unawakened soul... I can smell starlight and iron on your coat.")),
					"voice_file": fallback_ogg,
				})
			elif not openers.is_empty():
				var op_e: Dictionary = openers[randi() % openers.size()] as Dictionary
				fallback_ogg = String(op_e.get("voice_file", ""))
				out.append({
					"speaker": spk,
					"voice_id": vid,
					"text": String(op_e.get("text", "")),
					"voice_file": fallback_ogg,
				})
		else:
			var openers: Array = nd.get("openers", []) as Array
			if not openers.is_empty():
				var op_e: Dictionary = openers[randi() % openers.size()] as Dictionary
				fallback_ogg = String(op_e.get("voice_file", ""))
				out.append({
					"speaker": spk,
					"voice_id": vid,
					"text": String(op_e.get("text", "")),
					"voice_file": fallback_ogg,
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
				var f_ogg := String(f_e.get("voice_file", ""))
				if not f_ogg.is_empty():
					fallback_ogg = f_ogg
				out.append({
					"speaker": spk,
					"voice_id": vid,
					"text": String(f_e.get("text", "")),
					"voice_file": f_ogg,
				})

		# Interaction-only brief foreshadowing / memorial turn (backed by NPC's own existing OGG file)
		if not clue_info.is_empty():
			var mem_line := String(clue_info.get("memorial_line", ""))
			var f_line := mem_line if not mem_line.is_empty() else String(clue_info.get("line", ""))
			if not f_line.is_empty():
				out.append({
					"speaker": spk,
					"voice_id": vid,
					"text": f_line,
					"voice_file": fallback_ogg,
					"foreshadow_clue_id": String(clue_info.get("clue_id", "")),
					"foreshadow_target_volume": int(clue_info.get("target_volume", 0)),
					"foreshadow_character": String(clue_info.get("character_name", "")),
				})

		if not out.is_empty():
			return out

	# Fallback if voice_cast.json is missing
	var fb_lines: Array = [{"speaker": "Townsfolk", "text": "May the Taros cards favor your road today. " + standing_note}]
	if not clue_info.is_empty() and not String(clue_info.get("line", "")).is_empty():
		fb_lines.append({
			"speaker": String(clue_info.get("speaker", "Townsfolk")),
			"text": String(clue_info.get("line", "")),
			"foreshadow_clue_id": String(clue_info.get("clue_id", "")),
			"foreshadow_target_volume": int(clue_info.get("target_volume", 0)),
			"foreshadow_character": String(clue_info.get("character_name", "")),
		})
	return fb_lines


func get_npc_dialogue_choices(npc_id: String, lore_sys: Node = null, active_perfume_id: String = "") -> Array[Dictionary]:
	_ensure_voice_cast_loaded()
	var key := npc_id.strip_edges().to_lower()

	# 1. Lore / Foreshadowed Arc choice
	var lore_reply := "Whispers along the Brass Border speak of an Unwritten Card turning beneath the Fifth Epoch sky—keep your lantern lit and watch the academy cloisters."
	var clue_dict: Dictionary = {}
	if lore_sys != null and lore_sys.has_method("get_npc_foreshadowing_line"):
		clue_dict = lore_sys.call("get_npc_foreshadowing_line", npc_id, 1) as Dictionary
	else:
		clue_dict = get_lore_chronicle().get_npc_foreshadowing_line(npc_id, 1)
	if not clue_dict.is_empty():
		var mem_txt := String(clue_dict.get("memorial_line", ""))
		var clue_txt := mem_txt if not mem_txt.is_empty() else String(clue_dict.get("line", ""))
		if not clue_txt.is_empty():
			lore_reply = clue_txt

	# 2. Contextual Service choice (Guild / Trade / Workshop)
	var service_label := "Open Adventurers' Guild & Services"
	var service_reply := "Dawnlight's Guildhall and workshops stand open—let us see what contracts or tools fit your Sequence."
	var service_action := "open_guild"
	if key.contains("guild") or key.contains("voss") or key.contains("receptionist") or key.contains("captain") or key.contains("thorne") or key.contains("constable") or key.contains("bram"):
		service_label = "Open Guild Bounties & Rank Ledger"
		service_reply = "The Taros Adventurers' Guild ledger is open—choose a bounty that tests your Sequence."
		service_action = "open_guild"
	elif key.contains("merchant") or key.contains("amara") or key.contains("quartermaster") or key.contains("rell") or key.contains("elena") or key.contains("barkeep") or key.contains("doren") or key.contains("trader"):
		service_label = "Browse Trade Goods & Curiosities"
		service_reply = "Fresh stock from Harbor of Dawn and Tinkertown just cleared customs—take a look."
		service_action = "open_merchant"
	elif key.contains("forge") or key.contains("kaelen") or key.contains("alchemist") or key.contains("vesper") or key.contains("orin") or key.contains("tilda") or key.contains("vane") or key.contains("smith") or key.contains("machinist"):
		service_label = "Open Workshop, Forge & Alchemy"
		service_reply = "Step up to the bench—the crucibles are hot and the brass gears are freshly oiled."
		service_action = "open_workshop"

	# 3. Affinity / Compliment (+5% Affinity boost when wearing an active perfume)
	var perf_clean := active_perfume_id.strip_edges()
	var has_perfume := not perf_clean.is_empty()
	var perf_pretty := perf_clean.replace("_", " ").capitalize()
	var affinity_label := "Compliment (✦ %s +5%% Affinity)" % perf_pretty if has_perfume else "Offer a Warm Compliment"
	var affinity_reply := "What an exquisite fragrance of %s—your courtesy leaves a lasting mark on Dawnlight! (+5%% Affinity)" % perf_pretty if has_perfume else "Kind words travel further than brass sovereigns in this town. Thank you, wayfarer."
	var affinity_delta := 5 if has_perfume else 2

	# 4. Leave / Farewell
	var choices: Array[Dictionary] = [
		{
			"id": "lore",
			"label": "Ask about the Foreshadowed Arc",
			"reply_text": lore_reply,
			"affinity_delta": 1,
			"action": "",
		},
		{
			"id": "service",
			"label": service_label,
			"reply_text": service_reply,
			"affinity_delta": 0,
			"action": service_action,
		},
		{
			"id": "affinity",
			"label": affinity_label,
			"reply_text": affinity_reply,
			"affinity_delta": affinity_delta,
			"affinity_bonus_pct": 5 if has_perfume else 0,
			"perfume_bonus_applied": has_perfume,
			"action": "affinity_boost",
		},
		{
			"id": "leave",
			"label": "Farewell",
			"reply_text": "May the Fifth Epoch winds keep your lantern lit, traveler.",
			"affinity_delta": 0,
			"action": "close",
		},
	]
	return choices

