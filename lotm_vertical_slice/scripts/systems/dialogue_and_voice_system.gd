class_name DialogueAndVoiceSystem
extends Node

## Voiced Cutscenes, 16-NPC Randomized Dialogue & Hogwarts Legacy-Style Ambient Whispers:
## - Speaks dialogue using Godot 4.3+ OS TTS (DisplayServer.tts_speak) with distinct pitch/rate per character
## - Renders live typewriter subtitles under the screen
## - Periodically triggers Hogwarts Legacy-style ambient side-whispers randomly assembled from lore fragments
## - Every NPC has multiple randomized greeting, rumor, and favorability reaction variants

signal line_started(speaker: String, full_text: String, is_cutscene: bool)
signal typewriter_updated(speaker: String, visible_text: String, is_cutscene: bool)
signal sequence_finished(sequence_id: String)
signal ambient_whisper_heard(speaker: String, whisper_text: String)

const VOICE_PROFILES := {
	"Chronicler":         {"pitch": 0.85, "rate": 0.92},
	"Forgemaster Kaelen": {"pitch": 0.72, "rate": 0.95},
	"Merchant Amara":     {"pitch": 1.18, "rate": 1.05},
	"Alchemist Vesper":   {"pitch": 1.04, "rate": 0.90},
	"Captain Thorne":     {"pitch": 0.78, "rate": 1.00},
	"Machinist Orin":     {"pitch": 1.12, "rate": 1.12},
	"Archivist Maren":    {"pitch": 0.96, "rate": 0.88},
	"Constable Bram":     {"pitch": 0.80, "rate": 0.98},
	"Oracle Sybil":       {"pitch": 1.24, "rate": 0.84},
	"Barkeep Doren":      {"pitch": 0.84, "rate": 1.06},
	"Clocksmith Tilda":   {"pitch": 1.26, "rate": 1.10},
	"Inventor Vane":      {"pitch": 1.08, "rate": 1.15},
	"Quartermaster Rell": {"pitch": 0.75, "rate": 0.96},
	"Navigator Isolde":   {"pitch": 1.16, "rate": 0.94},
	"Ranger Sylva":       {"pitch": 1.14, "rate": 1.02},
	"Nomad Tariq":        {"pitch": 0.88, "rate": 0.94},
	"Frostwarden Bjorn":  {"pitch": 0.68, "rate": 0.88},
	"Master Kenji":       {"pitch": 0.74, "rate": 0.92},
	"Seer Kora":          {"pitch": 1.22, "rate": 0.86},
	"Shrine Whisper":     {"pitch": 0.65, "rate": 0.82},
	"Passing Whisper":    {"pitch": 1.05, "rate": 0.92}
}

# Modular Hogwarts Legacy-style ambient whisper fragments (randomly combined each time!)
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
var visible_chars: float = 0.0
var chars_per_sec: float = 44.0
var line_hold_timer: float = 0.0
var tts_enabled: bool = true
var voice_volume: float = 0.85
var ambient_volume: float = 0.45
var ambient_whispers_enabled: bool = true
var voice_rate_scale: float = 1.0
var subtitles_enabled: bool = true
var cached_voice_id: String = ""
var whisper_cooldown: float = 18.0
var voice_hint: String = "" # Non-empty when no OS TTS voice was found (shown once in the HUD log)

func _ready() -> void:
	var voices := DisplayServer.tts_get_voices_for_language("en")
	if not voices.is_empty():
		cached_voice_id = voices[0]
	else:
		voice_hint = "Voice lines muted: no OS text-to-speech voice found."
		if OS.get_name() == "Linux":
			voice_hint += " Install speech-dispatcher (e.g. sudo apt install speech-dispatcher espeak-ng) and restart."
		elif OS.get_name() == "Windows":
			voice_hint += " Add an English voice in Settings > Time & Language > Speech."
		elif OS.get_name() == "macOS":
			voice_hint += " Add a voice in System Settings > Accessibility > Spoken Content."
		push_warning(voice_hint)

func _process(delta: float) -> void:
	if not is_playing:
		return
	if visible_chars < float(active_full_text.length()):
		visible_chars = minf(float(active_full_text.length()), visible_chars + chars_per_sec * delta)
		typewriter_updated.emit(active_speaker, active_full_text.substr(0, int(visible_chars)), is_cutscene_active)
		if int(visible_chars) >= active_full_text.length():
			line_hold_timer = 2.8
	else:
		line_hold_timer -= delta
		if line_hold_timer <= 0.0 and not DisplayServer.tts_is_speaking():
			_next_line()

func tick_ambient_whispers(delta: float, region_name: String, is_ui_open: bool) -> void:
	if not ambient_whispers_enabled or is_playing or is_ui_open:
		return
	whisper_cooldown -= delta
	if whisper_cooldown > 0.0:
		return
	whisper_cooldown = randf_range(18.0, 30.0)
	var opener: String = WHISPER_OPENERS[randi() % WHISPER_OPENERS.size()]
	var pool: Array = WHISPER_BIOME_RUMORS.get(region_name, WHISPER_BIOME_RUMORS["Dawnlight Hub Plaza"])
	var rumor: String = String(pool[randi() % pool.size()])
	var closer: String = WHISPER_CLOSERS[randi() % WHISPER_CLOSERS.size()]
	var full_whisper := "%s %s %s" % [opener, rumor, closer]
	var side_label := "Whisper (Left)" if randf() < 0.5 else "Whisper (Right)"
	ambient_whisper_heard.emit(side_label, full_whisper)
	var w_vol := clampi(int(roundf(ambient_volume * 65.0)), 0, 100)
	if tts_enabled and w_vol > 0 and not cached_voice_id.is_empty() and not DisplayServer.tts_is_speaking():
		var rand_pitch := randf_range(0.78, 1.28)
		var rand_rate := clampf(randf_range(0.86, 1.08) * voice_rate_scale, 0.5, 2.0)
		DisplayServer.tts_speak(full_whisper, cached_voice_id, w_vol, rand_pitch, rand_rate, 0, false)

func play_cutscene(cutscene_id: String) -> void:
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
	DisplayServer.tts_stop()
	current_sequence_id = seq_id
	is_cutscene_active = cutscene
	queue = []
	for item in lines:
		if item is Dictionary:
			queue.append((item as Dictionary).duplicate(true))
	is_playing = true
	_next_line()

func advance_or_skip() -> void:
	if not is_playing:
		return
	if int(visible_chars) < active_full_text.length():
		visible_chars = float(active_full_text.length())
		typewriter_updated.emit(active_speaker, active_full_text, is_cutscene_active)
		line_hold_timer = 1.6
	else:
		DisplayServer.tts_stop()
		_next_line()

func _next_line() -> void:
	if queue.is_empty():
		is_playing = false
		is_cutscene_active = false
		sequence_finished.emit(current_sequence_id)
		return
	var item: Dictionary = queue.pop_front()
	active_speaker = String(item.get("speaker", "Narrator"))
	active_full_text = String(item.get("text", ""))
	visible_chars = 0.0
	line_hold_timer = 3.0
	line_started.emit(active_speaker, active_full_text, is_cutscene_active)
	typewriter_updated.emit(active_speaker, "", is_cutscene_active)
	_speak_line(active_speaker, active_full_text)

func _speak_line(speaker: String, text: String) -> void:
	var vol := clampi(int(roundf(voice_volume * 100.0)), 0, 100)
	if not tts_enabled or vol <= 0 or cached_voice_id.is_empty():
		return
	var prof: Dictionary = VOICE_PROFILES.get(speaker, {"pitch": 1.0, "rate": 1.0})
	var pitch := float(prof["pitch"]) + randf_range(-0.04, 0.04)
	var rate := clampf((float(prof["rate"]) + randf_range(-0.03, 0.03)) * voice_rate_scale, 0.5, 2.0)
	DisplayServer.tts_speak(text, cached_voice_id, vol, pitch, rate, 0, true)

func _pick(arr: Array) -> String:
	return String(arr[randi() % arr.size()])

func build_npc_dialogue(npc_id: String, race_name: String, favor_label: String, neutral_banner: bool, pathway: String) -> Array:
	var standing_note := _pick([
		"I see you fly the Neutral Banner—smart. Here, gold weighs the same for every bloodline.",
		"Under the Neutral Banner, old grudges stay outside my door. Fair terms only."
	]) if neutral_banner else _pick([
		"Word around the plaza puts %s at [%s] standing today." % [race_name, favor_label],
		"The winds of favor hold %s at [%s] right now—mind how merchants weigh your coin." % [race_name, favor_label]
	])

	match npc_id:
		"npc_forgemaster":
			return [
				{"speaker": "Forgemaster Kaelen", "text": _pick([
					"Steel doesn't care about titles, friend—only heat and hammer timing.",
					"Step up to the anvil! Keep the furnace near 72 percent if you want steel that sings.",
					"A dull blade won't scratch an Ash Wyvern's scales. Let's forge something worthy."
				]) + " " + standing_note},
				{"speaker": "Forgemaster Kaelen", "text": "Use the Realistic Forge beside me [E] to craft rare weapons, then march east toward Tinkertown."}
			]
		"npc_alchemist":
			return [
				{"speaker": "Alchemist Vesper", "text": _pick([
					"Ah, %s... I can smell starlight and iron on your coat." % ("an Unawakened soul" if pathway == "Unawakened Mortal" else "a walker of the " + pathway + " Path"),
					"Mind the glassware—one stray spark and we'll both wake up in the Astral mist."
				])},
				{"speaker": "Alchemist Vesper", "text": "Seek the glowing Unknown Pathway Shrines across the biomes first, then return to my Cauldron [E] to advance your Sequence."}
			]
		"npc_merchant":
			return [
				{"speaker": "Merchant Amara", "text": _pick([
					"Welcome to the finest stall in Dawnlight! Weapons, hooks, and rare curiosities.",
					"Coins talk, traveler—and bloodline reputation talks even louder."
				]) + " " + standing_note},
				{"speaker": "Merchant Amara", "text": "If regional bias ever raises my prices, buy my Neutral Banner—it locks trade to fair 1.0x rates."}
			]
		"npc_captain":
			return [
				{"speaker": "Captain Thorne", "text": _pick([
					"Salt in the air and thunder past the reef—just how I like it!",
					"My galleon is moored right at the pier. Press [E] aboard and sail the Endless Sea!"
				])},
				{"speaker": "Captain Thorne", "text": "Keep an eye out for Reef Leviathans past the lighthouse, and swing by Tinkertown to the southwest if you need steam-parts."}
			]
		"npc_orin":
			return [
				{"speaker": "Machinist Orin", "text": _pick([
					"Welcome to Tinkertown, hero! Every gear in this district runs on compressed steam and stubbornness.",
					"You made it past the wilds! The Grand Gear-Spire is singing at full pressure today."
				])},
				{"speaker": "Machinist Orin", "text": "Our Clockwork Conduit drew the Alpha Taros Rex out of the Obsidian Ashlands. Bring it down to finish Act II!"}
			]
		"npc_archivist":
			return [
				{"speaker": "Archivist Maren", "text": _pick([
					"Thirty Paths, thirty destinies... and not a single one can be bought with gold.",
					"The Chronicles say every biome hides a piece of the Shattered Deck."
				])},
				{"speaker": "Archivist Maren", "text": "Press [J] anytime to read your Story Journal, Side Missions, and Achievements."}
			]
		"npc_constable":
			return [
				{"speaker": "Constable Bram", "text": _pick([
					"Keep your lantern lit after dusk—Alley Gargoyles love the fog.",
					"All quiet in Dawnlight Plaza, though travelers report Thorn Raptors prowling the Whisperwoods."
				]) + " " + standing_note}
			]
		"npc_oracle":
			return [
				{"speaker": "Oracle Sybil", "text": _pick([
					"I drew three cards for you this morning: the Tower, the Wheel, and the Clockwork Crown.",
					"Your shadow walks beside a dragon and a gear. Tinkertown awaits your footsteps.",
					"Knock a great beast unconscious with heavy blows, and its spirit yields twice as fast."
				])}
			]
		"npc_barkeep":
			return [
				{"speaker": "Barkeep Doren", "text": _pick([
					"Warm cider, hot rumors! Word is the Obsidian Ashlands are glowing brighter tonight.",
					"Heard someone sailed a galleon straight around the globe and back before dawn!"
				]) + " " + standing_note}
			]
		"npc_tilda":
			return [
				{"speaker": "Clocksmith Tilda", "text": _pick([
					"Mind your boots around the steam-valves! Tinkertown was built for speed, not naps.",
					"If a Steam Sentinel locks eyes with you, don't strike first—they're neutral unless provoked!"
				])}
			]
		"npc_vane":
			return [
				{"speaker": "Inventor Vane", "text": _pick([
					"Astral Waygates! Drop up to two Personal Anchors with [U], then warp across the world in [M]!",
					"Once you awaken a Pathway, press [G] to Astral Blink right past an enemy's lunge!"
				])}
			]
		"npc_rell":
			return [
				{"speaker": "Quartermaster Rell", "text": _pick([
					"Crates from Tinkertown, spice from Sunscorch Desert—every biome trades through this pier.",
					"Watch the Tide Snappers along the beach; their shells are tougher than ship-oak."
				]) + " " + standing_note}
			]
		"npc_isolde":
			return [
				{"speaker": "Navigator Isolde", "text": _pick([
					"From the Lighthouse you can see all six biomes when the Render Distance is high!",
					"Set your compass north for the Ashlands, west for the Whisperwoods, or southwest for Frostpeak Tundra."
				])}
			]
		"npc_sylva":
			return [
				{"speaker": "Ranger Sylva", "text": _pick([
					"Tread softly in the Whisperwoods. Mossback Striders and Glimmer Stags won't harm you unless startled.",
					"Canopy Stalkers and Thorn Raptors hunt by scent—use a Perfect Dodge [Q] when they glow gold!"
				])}
			]
		"npc_tariq":
			return [
				{"speaker": "Nomad Tariq", "text": _pick([
					"The Sunscorch Desert tests every traveler's hydration and nerve.",
					"Dune Carapaces are peaceful until struck, but Sunscale Scorpions and Mirage Serpents attack on sight."
				]) + " " + standing_note}
			]
		"npc_bjorn":
			return [
				{"speaker": "Frostwarden Bjorn", "text": _pick([
					"Cold wind off Frostpeak! Respect the Glacial Mammoths and keep your steel ready for Direwolves.",
					"If you hear wings overhead in the snow, that's a Rime Drake—parry [F] right as it dives!"
				])}
			]
		"npc_armament_tutor":
			return [
				{"speaker": "Master Kenji", "text": _pick([
					"Iron breaks, traveler. Willpower hardened into Armament Aura does not.",
					"You seek the obsidian coat of the old brawlers? Bring 75 gold and clench your fists."
				])},
				{"speaker": "Master Kenji", "text": "Toggle Armament Aura with [H]. Every strike you land with fists, gauntlets, claws, or blades feeds your Aura—from Stage 0 Knuckles all the way to Stage 5 Full-Body Sovereign Aura!"}
			]
		"npc_observation_tutor":
			return [
				{"speaker": "Seer Kora", "text": _pick([
					"Close your eyes and hear the strike before the beast even lifts its claw.",
					"Instinct is not luck—it is Observation Aura. Bring 100 gold and I will open your inner sight."
				])},
				{"speaker": "Seer Kora", "text": "Toggle Observation Aura with [K]. Every attack you auto-dodge builds Instinct XP, expanding your dodge charges from 2 up to 8!"}
			]
		_:
			return [{"speaker": "Townsfolk", "text": "May the Tarot cards favor your road today. " + standing_note}]
