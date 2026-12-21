extends TarosTestSuite

const DialogueScript := preload("res://scripts/systems/dialogue_and_voice_system.gd")

const EXPECTED_PROFILES: Array[String] = [
	"heroic_baritone",
	"spirited_alto",
	"seasoned_veteran",
	"swift_rogue",
	"arcane_mystic",
	"custom_user",
]

const ALL_NAMED_NPCS: Array[String] = [
	"npc_forgemaster", "npc_alchemist", "npc_merchant", "npc_captain",
	"npc_orin", "npc_archivist", "npc_constable", "npc_oracle",
	"npc_barkeep", "npc_tilda", "npc_vane", "npc_rell",
	"npc_isolde", "npc_sylva", "npc_tariq", "npc_bjorn",
	"npc_armament_tutor", "npc_observation_tutor", "townsfolk",
	"tutorial_instructor",
]

var dlg: DialogueAndVoiceSystem = null


func suite_name() -> String:
	return "real_voices_and_custom_packs"


func before_each() -> void:
	dlg = track_child(DialogueScript.new(), root) as DialogueAndVoiceSystem


func _check_audio_file(path: String) -> String:
	if path.is_empty():
		return "empty path"
	if not (path.ends_with(".ogg") or path.ends_with(".wav")):
		return "unsupported extension: %s" % path
	var abs_p := ProjectSettings.globalize_path(path) if (path.begins_with("res://") or path.begins_with("user://")) else path
	if not FileAccess.file_exists(abs_p):
		return "missing file: %s" % path
	var f := FileAccess.open(abs_p, FileAccess.READ)
	if f == null:
		return "cannot open: %s" % path
	var sz := f.get_length()
	f.close()
	if sz < 512:
		return "file too small (%dB): %s" % [sz, path]
	return ""


func _make_pcm16_wav_bytes(sample_rate: int = 22050, num_samples: int = 2205) -> PackedByteArray:
	var data_size := num_samples * 2
	var buf := PackedByteArray()
	buf.resize(44 + data_size)
	# RIFF header
	buf.encode_u32(0, 0x46464952) # "RIFF"
	buf.encode_u32(4, 36 + data_size)
	buf.encode_u32(8, 0x45564157) # "WAVE"
	# fmt chunk
	buf.encode_u32(12, 0x20746D66) # "fmt "
	buf.encode_u32(16, 16)
	buf.encode_u16(20, 1) # PCM
	buf.encode_u16(22, 1) # mono
	buf.encode_u32(24, sample_rate)
	buf.encode_u32(28, sample_rate * 2)
	buf.encode_u16(32, 2) # block align
	buf.encode_u16(34, 16) # bits per sample
	# data chunk
	buf.encode_u32(36, 0x61746164) # "data"
	buf.encode_u32(40, data_size)
	for i in range(num_samples):
		var s := int(roundf(sin(float(i) * 0.12) * 14000.0))
		buf.encode_s16(44 + i * 2, s)
	return buf


func test_six_player_voice_profiles_and_real_human_clips() -> void:
	var profiles := dlg.get_player_voice_profiles()
	assert_eq(profiles.size(), 6, "exactly 6 selectable player voice profiles returned")

	var ids: Array[String] = []
	for p in profiles:
		ids.append(String(p.get("id", "")))
	for expected_id in EXPECTED_PROFILES:
		assert_true(ids.has(expected_id), "profile list contains '%s'" % expected_id)

	assert_false(dlg.set_player_voice_profile("nonexistent_voice"), "invalid profile id rejected")

	var bad: Array[String] = []
	for pid in EXPECTED_PROFILES:
		assert_true(dlg.set_player_voice_profile(pid), "set_player_voice_profile('%s') succeeds" % pid)
		assert_eq(dlg.get_player_voice_profile(), pid, "active profile matches '%s'" % pid)
		var prev_path := dlg.preview_player_voice(pid)
		var perr := _check_audio_file(prev_path)
		if not perr.is_empty():
			bad.append("preview(%s): %s" % [pid, perr])
		if pid != "custom_user":
			for cat in ["attack", "heavy", "dodge", "parry", "hurt", "greeting", "victory"]:
				dlg._last_bark_ms = -100000
				var bp := dlg.play_player_bark(cat)
				if not bp.contains("/real_human/"):
					bad.append("bark(%s/%s) not real_human: %s" % [pid, cat, bp])
				var berr := _check_audio_file(bp)
				if not berr.is_empty():
					bad.append("bark(%s/%s): %s" % [pid, cat, berr])

	assert_true(bad.is_empty(), "all 6 profiles & real-human clips valid (errors: %s)" % [", ".join(bad.slice(0, 6))])

	# Villain taunts prioritize real human recordings
	for sp in ["Oni_Hanpon", "Oni_Tennen_Suit", "Obsidian_Oni", "Alpha_Taros_Rex", "Alley_Gargoyle"]:
		dlg._last_taunt_ms = -100000
		var vp := dlg.play_villain_taunt(sp)
		assert_true(vp.contains("/real_human/"), "villain taunt '%s' uses real human audio (%s)" % [sp, vp])
		assert_eq(_check_audio_file(vp), "", "villain taunt '%s' file valid" % sp)


func test_custom_voice_dropin_wav_and_ogg_loading() -> void:
	dlg.ensure_custom_voices_dir()
	var root_dir := dlg.get_custom_voices_dir_path()
	assert_false(root_dir.is_empty(), "custom voices dir path is non-empty")
	var readme_path := "user://custom_voices/my_voice/README.txt"
	assert_true(FileAccess.file_exists(readme_path), "auto-created README.txt in user://custom_voices/my_voice/")

	var packs_before := dlg.scan_custom_voice_packs()
	assert_true(packs_before.has("my_voice"), "scan_custom_voice_packs includes 'my_voice'")

	# Create a temporary custom voice pack with both a synthesized .wav and a copied .ogg
	var test_pack := "zz_unit_test_voice"
	var test_dir_abs := ProjectSettings.globalize_path("user://custom_voices/%s" % test_pack)
	DirAccess.make_dir_recursive_absolute(test_dir_abs)

	var wav_user := "user://custom_voices/%s/greeting_1.wav" % test_pack
	var fw := FileAccess.open(wav_user, FileAccess.WRITE)
	assert_not_null(fw, "opened temp wav for writing")
	if fw != null:
		fw.store_buffer(_make_pcm16_wav_bytes(22050, 4410))
		fw.close()

	var ogg_src := FileAccess.open("res://assets/third_party/voices/real_human/heroic_baritone/attack_0.ogg", FileAccess.READ)
	var ogg_user := "user://custom_voices/%s/attack_1.ogg" % test_pack
	if ogg_src != null:
		var obuf := ogg_src.get_buffer(ogg_src.get_length())
		ogg_src.close()
		var fo := FileAccess.open(ogg_user, FileAccess.WRITE)
		if fo != null:
			fo.store_buffer(obuf)
			fo.close()

	var packs_after := dlg.scan_custom_voice_packs()
	assert_true(packs_after.has(test_pack), "scan discovers newly added custom pack '%s'" % test_pack)
	assert_true(dlg.set_custom_voice_pack(test_pack), "set_custom_voice_pack accepts valid pack name")
	assert_false(dlg.set_custom_voice_pack("../escape"), "set_custom_voice_pack rejects path traversal")

	var wav_stream := dlg.load_custom_audio_stream(wav_user)
	assert_not_null(wav_stream, "runtime PCM WAV loader decodes .wav")
	assert_true(wav_stream is AudioStreamWAV, "decoded WAV is AudioStreamWAV")
	if wav_stream is AudioStreamWAV:
		assert_eq((wav_stream as AudioStreamWAV).mix_rate, 22050, "WAV mix_rate preserved")
		assert_eq((wav_stream as AudioStreamWAV).format, AudioStreamWAV.FORMAT_16_BITS, "WAV 16-bit format preserved")

	var ogg_stream := dlg.load_custom_audio_stream(ogg_user)
	assert_not_null(ogg_stream, "runtime OGG loader decodes .ogg")

	dlg.set_player_voice_profile("custom_user")
	var previewed := dlg.preview_custom_voice(test_pack)
	assert_eq(previewed, wav_user, "preview_custom_voice prefers custom greeting_1.wav")
	dlg._last_bark_ms = -100000
	var atk_path := dlg.play_player_bark("attack")
	assert_eq(atk_path, ogg_user, "custom_user uses custom attack_1.ogg for attack bark")
	dlg._last_bark_ms = -100000
	var fallback_path := dlg.play_player_bark("hurt")
	assert_true(fallback_path.contains("/heroic_baritone/"), "missing custom slot falls back to heroic_baritone (%s)" % fallback_path)

	# Cleanup temporary pack directory
	DirAccess.remove_absolute(ProjectSettings.globalize_path(wav_user))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(ogg_user))
	DirAccess.remove_absolute(test_dir_abs)


func test_interaction_only_npc_voices_and_no_unsolicited_chatter() -> void:
	assert_false(dlg.ambient_npc_chatter_enabled, "ambient_npc_chatter_enabled defaults to false")

	var whisper_count: int = 0
	dlg.ambient_whisper_heard.connect(func(_s: String, _t: String): whisper_count += 1)
	dlg.whisper_cooldown = 0.01
	for i in range(10):
		dlg.tick_ambient_whispers(10.0, "Dawnlight Hub Plaza", false)
	assert_eq(whisper_count, 0, "tick_ambient_whispers never fires unsolicited chatter when ambient_npc_chatter_enabled is false")

	var distinct_clips: Dictionary = {}
	var bad: Array[String] = []
	for nid in ALL_NAMED_NPCS:
		for ev in ["greet", "trade", "theft"]:
			dlg._last_npc_interact_ms = -100000
			var path := dlg.play_npc_interaction_voice(nid, "", ev)
			if not path.contains("/real_human/"):
				bad.append("%s/%s not real_human: %s" % [nid, ev, path])
			var err := _check_audio_file(path)
			if not err.is_empty():
				bad.append("%s/%s: %s" % [nid, ev, err])
			distinct_clips[path] = true

	for prof in ["Blacksmith", "Alchemist", "Librarian", "Farmer", "Fisherman", "Merchant", "Artificer", "Instructor"]:
		dlg._last_npc_interact_ms = -100000
		var ppath := dlg.play_npc_interaction_voice("trader_%s" % prof.to_lower(), prof, "greet")
		var perr := _check_audio_file(ppath)
		if not perr.is_empty():
			bad.append("profession %s: %s" % [prof, perr])
		distinct_clips[ppath] = true

	assert_true(bad.is_empty(), "all NPC & trader interaction voices valid (errors: %s)" % [", ".join(bad.slice(0, 6))])
	assert_gt(distinct_clips.size(), 10, "distinct real-human clips used across NPCs/professions (got %d)" % distinct_clips.size())
