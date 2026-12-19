extends TarosTestSuite

const DialogueScript := preload("res://scripts/systems/dialogue_and_voice_system.gd")
const GameCatalogScript := preload("res://scripts/data/game_catalog.gd")

const ALL_NPC_IDS: Array[String] = [
	"npc_forgemaster", "npc_alchemist", "npc_merchant", "npc_captain",
	"npc_orin", "npc_archivist", "npc_constable", "npc_oracle",
	"npc_barkeep", "npc_tilda", "npc_vane", "npc_rell",
	"npc_isolde", "npc_sylva", "npc_tariq", "npc_bjorn",
	"npc_armament_tutor", "npc_observation_tutor", "townsfolk"
]

var dlg: DialogueAndVoiceSystem = null


func suite_name() -> String:
	return "voices"


func before_each() -> void:
	dlg = track_child(DialogueScript.new(), root) as DialogueAndVoiceSystem


func _check_ogg_exists(res_path: String) -> String:
	if res_path.is_empty():
		return "empty voice_file path"
	if not res_path.ends_with(".ogg"):
		return "not an .ogg file: %s" % res_path
	if not FileAccess.file_exists(res_path):
		return "missing file on disk: %s" % res_path
	var f := FileAccess.open(res_path, FileAccess.READ)
	if f == null:
		return "cannot open file: %s" % res_path
	var sz: int = f.get_length()
	f.close()
	if sz < 512:
		return "suspiciously small OGG (%d bytes): %s" % [sz, res_path]
	return ""


func test_voice_cast_has_at_least_eight_distinct_voices() -> void:
	var cast: Dictionary = dlg.get_voice_cast_data()
	assert_false(cast.is_empty(), "res://data/voice_cast.json loads non-empty data")
	var voices: Dictionary = cast.get("voices", {}) as Dictionary
	var distinct_speakers: Dictionary = {}
	var roles_seen: Dictionary = {}
	for vid in voices:
		var vinfo: Dictionary = voices[vid] as Dictionary
		var spk_val: Variant = vinfo.get("speaker", "")
		var spk_str: String = "" if spk_val == null else str(spk_val)
		var model_key := "%s|%s" % [str(vinfo.get("model", "")), spk_str]
		distinct_speakers[model_key] = true
		roles_seen[str(vinfo.get("role", ""))] = true

	assert_gt(distinct_speakers.size(), 7, "at least 8 distinct physical voice speakers exist (got %d)" % distinct_speakers.size())
	assert_gt(voices.size(), 19, "character voice cast covers NPCs, villains, barks, whispers (got %d)" % voices.size())
	for required_role in ["narrator", "merchant", "oracle", "villain", "player_bark", "whisper"]:
		assert_true(roles_seen.has(required_role), "voice cast includes role '%s'" % required_role)


func test_every_npc_line_resolves_to_existing_ogg() -> void:
	var bad: Array[String] = []
	var favor_labels: Array[String] = ["Honored (+20)", "Favored (+8)", "Neutral (+0)", "Wary (-8)", "Distrusted (-22)"]
	var pathways: Array[String] = ["Unawakened Mortal", "Chronos Weaver", "Solar Herald", "Shadow Sovereign"]
	var npcs_map: Dictionary = dlg.get_voice_cast_data().get("npcs", {}) as Dictionary

	for npc_id in ALL_NPC_IDS:
		if not npcs_map.has(npc_id):
			bad.append("missing npc entry in voice_cast.json: %s" % npc_id)
			continue
		var nd: Dictionary = npcs_map[npc_id] as Dictionary
		var openers: Array = nd.get("openers", []) as Array
		for op in openers:
			var err := _check_ogg_exists(String((op as Dictionary).get("voice_file", "")))
			if not err.is_empty():
				bad.append("%s opener: %s" % [npc_id, err])
		var followups: Array = nd.get("followups", []) as Array
		for fu in followups:
			var err := _check_ogg_exists(String((fu as Dictionary).get("voice_file", "")))
			if not err.is_empty():
				bad.append("%s followup: %s" % [npc_id, err])
		var banners: Array = nd.get("standing_banner", []) as Array
		for bn in banners:
			var err := _check_ogg_exists(String((bn as Dictionary).get("voice_file", "")))
			if not err.is_empty():
				bad.append("%s banner: %s" % [npc_id, err])
		var tiers: Dictionary = nd.get("standing_tiers", {}) as Dictionary
		for tk in tiers:
			var err := _check_ogg_exists(String((tiers[tk] as Dictionary).get("voice_file", "")))
			if not err.is_empty():
				bad.append("%s standing[%s]: %s" % [npc_id, tk, err])

		# Runtime build_npc_dialogue check across standing/banner/pathway combos
		for i in range(favor_labels.size()):
			var lines := dlg.build_npc_dialogue(npc_id, "Human", favor_labels[i], i == 0, pathways[i % pathways.size()])
			if lines.is_empty():
				bad.append("build_npc_dialogue returned empty for %s" % npc_id)
				continue
			for li in range(lines.size()):
				var ldict: Dictionary = lines[li] as Dictionary
				var resolved := dlg.resolve_voice_file(ldict)
				var err := _check_ogg_exists(resolved)
				if not err.is_empty():
					bad.append("build_npc_dialogue(%s)[%d]: %s" % [npc_id, li, err])

	# Verify all 31 Alchemist Vesper pathway lines exist
	var alch: Dictionary = npcs_map.get("npc_alchemist", {}) as Dictionary
	var pw_openers: Dictionary = alch.get("pathway_openers", {}) as Dictionary
	for pw in GameCatalogScript.ARCANE_PATHWAYS:
		if not pw_openers.has(pw):
			bad.append("npc_alchemist missing pathway_opener for '%s'" % pw)
		else:
			var err := _check_ogg_exists(String((pw_openers[pw] as Dictionary).get("voice_file", "")))
			if not err.is_empty():
				bad.append("npc_alchemist pathway '%s': %s" % [pw, err])

	assert_true(bad.is_empty(), "every NPC dialogue line resolves to existing OGG (errors: %s)" % [", ".join(bad.slice(0, 6))])


func test_cutscenes_whispers_villains_and_player_barks_resolve() -> void:
	var cast: Dictionary = dlg.get_voice_cast_data()
	var bad: Array[String] = []

	var cutscenes: Dictionary = cast.get("cutscenes", {}) as Dictionary
	for cid in ["prologue", "awakening", "tinkertown_arrival"]:
		if not cutscenes.has(cid):
			bad.append("missing cutscene: %s" % cid)
			continue
		for item in (cutscenes[cid] as Array):
			var err := _check_ogg_exists(String((item as Dictionary).get("voice_file", "")))
			if not err.is_empty():
				bad.append("cutscene %s: %s" % [cid, err])

	var whispers: Dictionary = cast.get("whispers_by_biome", {}) as Dictionary
	var whisper_voices: Dictionary = {}
	for biome in DialogueScript.WHISPER_BIOME_RUMORS:
		if not whispers.has(biome):
			bad.append("missing whisper pool for biome: %s" % biome)
			continue
		for item in (whispers[biome] as Array):
			var wd := item as Dictionary
			whisper_voices[String(wd.get("voice_id", ""))] = true
			var err := _check_ogg_exists(String(wd.get("voice_file", "")))
			if not err.is_empty():
				bad.append("whisper %s: %s" % [biome, err])
	assert_gt(whisper_voices.size(), 3, "ambient whispers use multiple distinct voices (got %d)" % whisper_voices.size())

	var villains: Dictionary = cast.get("villains", {}) as Dictionary
	for sp in ["Oni_Hanpon", "Oni_Tennen_Suit", "Obsidian_Oni", "Alpha_Taros_Rex", "Alley_Gargoyle"]:
		if not villains.has(sp):
			bad.append("missing villain voice lines: %s" % sp)
			continue
		for item in (villains[sp] as Array):
			var err := _check_ogg_exists(String((item as Dictionary).get("voice_file", "")))
			if not err.is_empty():
				bad.append("villain %s: %s" % [sp, err])

	var barks: Dictionary = cast.get("player_barks", {}) as Dictionary
	for pv in ["player_male", "player_female", "player_neutral"]:
		if not barks.has(pv):
			bad.append("missing player bark voice: %s" % pv)
			continue
		var pvd: Dictionary = barks[pv] as Dictionary
		for cat in ["attack_light", "attack_heavy", "dodge", "parry", "hurt", "level_up", "shrine_awaken"]:
			var arr: Array = pvd.get(cat, []) as Array
			if arr.is_empty():
				bad.append("missing bark category %s/%s" % [pv, cat])
			for item in arr:
				var err := _check_ogg_exists(String((item as Dictionary).get("voice_file", "")))
				if not err.is_empty():
					bad.append("bark %s/%s: %s" % [pv, cat, err])

	assert_true(bad.is_empty(), "cutscenes/whispers/villains/barks resolve to existing OGGs (errors: %s)" % [", ".join(bad.slice(0, 6))])


func test_no_dev_hint_and_dialogue_playback_lifecycle() -> void:
	assert_eq(dlg.voice_hint, "", "voice_hint is empty (no dev-facing speech-dispatcher apt prompt)")
	assert_false(dlg.voice_hint.contains("speech-dispatcher"), "no speech-dispatcher hint")

	var started_clips: Array[String] = []
	var finished_seqs: Array[String] = []
	dlg.voice_clip_started.connect(func(_spk: String, _vid: String, path: String): started_clips.append(path))
	dlg.sequence_finished.connect(func(sid: String): finished_seqs.append(sid))

	dlg.play_cutscene("awakening")
	assert_true(dlg.is_playing and dlg.is_cutscene_active, "play_cutscene enters active cutscene state")
	assert_eq(started_clips.size(), 1, "first cutscene line starts voice clip")

	# Advance through line 1 -> line 2 -> finish
	dlg.advance_or_skip()
	dlg.advance_or_skip()
	assert_eq(started_clips.size(), 2, "second cutscene line starts second distinct voice clip")
	dlg.advance_or_skip()
	dlg.advance_or_skip()
	assert_false(dlg.is_playing, "cutscene finishes cleanly after last line")
	assert_true(finished_seqs.has("awakening"), "sequence_finished emitted for awakening")

	# Verify villain taunt & player bark helpers return valid paths
	var vpath := dlg.play_villain_taunt("Alpha_Taros_Rex")
	assert_eq(_check_ogg_exists(vpath), "", "villain taunt resolves to valid OGG")
	var bpath := dlg.play_player_bark("parry", "female")
	assert_eq(_check_ogg_exists(bpath), "", "player bark resolves to valid OGG")
	dlg._ensure_local_players()
	assert_ne(AudioServer.get_bus_index(&"Voice"), -1, "Voice audio bus exists in AudioServer")
	assert_not_null(dlg._voice_player, "DialogueVoicePlayer exists")
	if dlg._voice_player != null:
		assert_eq(dlg._voice_player.bus, &"Voice", "DialogueVoicePlayer routes to the Voice bus")
	if dlg._whisper_player != null:
		assert_eq(dlg._whisper_player.bus, &"Voice", "AmbientWhisperPlayer routes to the Voice bus")
	if dlg._bark_player != null:
		assert_eq(dlg._bark_player.bus, &"Voice", "CombatBarkPlayer routes to the Voice bus")

	var mock_am := track_child(Node.new(), root)
	mock_am.name = "AudioManager"
	assert_eq(dlg._get_audio_manager(), mock_am, "DialogueAndVoiceSystem resolves sibling AudioManager")
