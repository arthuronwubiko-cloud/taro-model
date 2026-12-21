extends TarosTestSuite

## Automated verification for the 27-Volume Taros Saga (Volumes I-VI playable,
## Volumes VII/VIII/XI primary foreshadowing), Dawnspire Academy & Taros Guildhall
## lore, mandatory fallen_characters memorial consequences, interaction-only NPC
## conversations, and 0 banned IP tokens hygiene.

const LoreScript := preload("res://scripts/systems/lore_chronicle_system.gd")
const StoryScript := preload("res://scripts/systems/story_and_faction_system.gd")
const DialogueScript := preload("res://scripts/systems/dialogue_and_voice_system.gd")
const TradeScript := preload("res://scripts/systems/villager_trade_system.gd")


func suite_name() -> String:
	return "lore_plot_and_foreshadowing"


func test_27_volume_saga_catalog_and_six_playable_volumes() -> void:
	var lc: LoreChronicleSystem = track_child(LoreScript.new(), root) as LoreChronicleSystem
	var catalog: Array = lc.get_saga_volume_list()
	assert_eq(catalog.size(), 27, "saga catalog contains all 27 volumes")

	var playable_vols: Array[int] = []
	var primary_foreshadow_vols: Array[int] = []
	for i in range(catalog.size()):
		var v: Dictionary = catalog[i] as Dictionary
		var num: int = int(v.get("volume", 0))
		assert_eq(num, i + 1, "volume index %d matches volume number %d" % [i, num])
		assert_false(String(v.get("title", "")).strip_edges().is_empty(), "volume %d has non-empty title" % num)
		assert_false(String(v.get("summary", "")).strip_edges().is_empty(), "volume %d has non-empty summary" % num)
		if bool(v.get("playable_in_game", false)):
			playable_vols.append(num)
		if bool(v.get("primary_foreshadow_target", false)):
			primary_foreshadow_vols.append(num)

	assert_eq(playable_vols, [1, 2, 3, 4, 5, 6], "Volumes 1..6 are marked playable_in_game")
	assert_eq(primary_foreshadow_vols, [7, 8, 11], "Volumes 7, 8, and 11 (+1, +2, +5 after Vol. 6) are primary foreshadow targets")

	var playable_defs: Array = lc.get_playable_volumes()
	assert_eq(playable_defs.size(), 6, "playable_volumes contains all 6 detailed playable arcs")
	for pv_var in playable_defs:
		var pv: Dictionary = pv_var as Dictionary
		var vn: int = int(pv.get("volume", 0))
		assert_false(String(pv.get("central_mystery", "")).is_empty(), "Vol %d has central_mystery" % vn)
		assert_false(String(pv.get("acting_tenet", "")).is_empty(), "Vol %d has acting_tenet" % vn)
		assert_false(String(pv.get("climactic_twist", "")).is_empty(), "Vol %d has climactic_twist" % vn)
		assert_false(String(pv.get("cliffhanger", "")).is_empty(), "Vol %d has cliffhanger" % vn)
		assert_gt((pv.get("landmark_buildings", []) as Array).size(), 0, "Vol %d references walk-through landmark buildings" % vn)


func test_all_80_main_quests_mapped_across_volumes_1_to_6_and_progress_helpers() -> void:
	var lc: LoreChronicleSystem = track_child(LoreScript.new(), root) as LoreChronicleSystem
	var story: StoryAndFactionSystem = track_child(StoryScript.new(), root) as StoryAndFactionSystem
	story._build_campaign_quests_and_achievements()

	assert_eq(story.main_missions.size(), 80, "campaign preserves all 80 main quests")
	assert_eq(story.side_quests.size(), 20, "campaign preserves all 20 side quests")
	assert_eq(story.achievements.size(), 140, "campaign preserves all 140 achievements")
	assert_eq(story.get_current_volume(), 1, "new campaign starts in Volume 1")

	var vol_counts: Dictionary = {1: 0, 2: 0, 3: 0, 4: 0, 5: 0, 6: 0}
	var foreshadow_counts: Dictionary = {7: 0, 8: 0, 11: 0}
	for m_var in story.main_missions:
		var m: Dictionary = m_var as Dictionary
		var qid := String(m.get("id", ""))
		var vol := int(m.get("volume", 0))
		assert_true(vol >= 1 and vol <= 6, "quest %s mapped to valid playable volume (%d)" % [qid, vol])
		assert_eq(vol, lc.get_volume_for_quest(qid), "StoryAndFactionSystem & LoreChronicleSystem agree on volume for %s" % qid)
		assert_false(String(m.get("volume_title", "")).is_empty(), "quest %s has volume_title" % qid)
		assert_false(String(m.get("lore_hook", "")).is_empty(), "quest %s has lore_hook" % qid)
		vol_counts[vol] = int(vol_counts.get(vol, 0)) + 1
		var fvol := int(m.get("foreshadows_volume", 0))
		if foreshadow_counts.has(fvol):
			foreshadow_counts[fvol] = int(foreshadow_counts[fvol]) + 1

	for v in [1, 2, 3, 4, 5, 6]:
		var prog := story.get_volume_progress(v)
		assert_gt(int(vol_counts[v]), 0, "Volume %d has assigned main quests" % v)
		assert_eq(int(prog.get("total", 0)), int(vol_counts[v]), "get_volume_progress(%d) total matches quest count" % v)
		assert_eq(int(prog.get("completed", -1)), 0, "Volume %d starts at 0 completed" % v)

	for fv in [7, 8, 11]:
		assert_gt(int(foreshadow_counts[fv]), 0, "Main quests actively foreshadow Volume %d (count=%d)" % [fv, int(foreshadow_counts[fv])])


func test_foreshadowed_characters_and_interaction_only_npc_conversations() -> void:
	var lc: LoreChronicleSystem = track_child(LoreScript.new(), root) as LoreChronicleSystem
	var dlg: DialogueAndVoiceSystem = track_child(DialogueScript.new(), root) as DialogueAndVoiceSystem
	var trade: VillagerTradeSystem = track_child(TradeScript.new(), root) as VillagerTradeSystem
	dlg.lore_chronicle = lc
	trade.bind_systems(null, null, null, dlg)

	# Verify all 6 foreshadowed future-volume characters across Volumes 7, 8, 11
	var v7_chars := lc.get_foreshadowed_characters(7)
	var v8_chars := lc.get_foreshadowed_characters(8)
	var v11_chars := lc.get_foreshadowed_characters(11)
	assert_eq(v7_chars.size(), 2, "Volume 7 has 2 foreshadowed characters (Bellweather & Sister Maren Vane)")
	assert_eq(v8_chars.size(), 2, "Volume 8 has 2 foreshadowed characters (Soren Noctis & Admiral Cassian Drell)")
	assert_eq(v11_chars.size(), 2, "Volume 11 has 2 foreshadowed characters (Lady Vespera Hollow & The Pale Sovereign)")

	# Interaction-only guard: ambient chatter stays strictly disabled
	assert_false(dlg.ambient_npc_chatter_enabled, "ambient_npc_chatter_enabled remains false")

	# Prologue monologue sets up 27 Volumes, Unwritten Card, Dawnspire Academy, and Silver Monocle
	var intro_lines: Array[String] = []
	dlg.line_started.connect(func(_s: String, txt: String, _c: bool) -> void: intro_lines.append(txt))
	dlg.play_intro_narration()
	assert_true(dlg.is_playing, "play_intro_narration starts prologue cutscene")
	dlg.advance_or_skip()
	dlg.advance_or_skip()
	dlg.advance_or_skip()
	dlg.advance_or_skip()
	var joined_intro := " ".join(PackedStringArray(intro_lines)).to_lower()
	assert_true(joined_intro.contains("twenty-seven"), "prologue introduces the 27-Volume cycle")
	assert_true(joined_intro.contains("unwritten card"), "prologue introduces the Unwritten Card")
	assert_true(joined_intro.contains("silver monocle"), "prologue plants the first whisper of the Silver Monocle")

	# Signal + clue discovery across named town, Academy, and Guildhall NPCs
	var discovered_targets: Dictionary = {}
	var signal_count := {"n": 0}
	lc.foreshadowing_clue_discovered.connect(func(_cid: String, tvol: int, _cname: String, _line: String) -> void:
		signal_count["n"] = int(signal_count["n"]) + 1
		discovered_targets[tvol] = true
	)

	var test_npcs: Array[String] = [
		"npc_archivist", "npc_forgemaster", "npc_oracle", "npc_sylva",
		"npc_tariq", "npc_bjorn", "npc_orin", "npc_tilda", "npc_vane",
		"npc_captain", "npc_rell", "npc_isolde",
		"npc_guildmaster_voss", "npc_guild_receptionist",
		"npc_student_kaelen", "npc_student_sera", "npc_prof_rowan", "npc_rival_vex",
	]
	for nid in test_npcs:
		var lines: Array = dlg.build_npc_dialogue(nid, "Human", "Neutral (+0)", false, "Unawakened Mortal", 6)
		assert_gt(lines.size(), 0, "build_npc_dialogue returns lines for %s" % nid)
		var last_line: Dictionary = lines[lines.size() - 1] as Dictionary
		assert_false(String(last_line.get("foreshadow_clue_id", "")).is_empty(), "%s dialogue includes a foreshadowing clue" % nid)
		assert_true(int(last_line.get("foreshadow_target_volume", 0)) in [7, 8, 11], "%s targets Vol. 7, 8, or 11" % nid)

	assert_true(discovered_targets.has(7), "NPC conversations unlocked Volume 7 foreshadowing")
	assert_true(discovered_targets.has(8), "NPC conversations unlocked Volume 8 foreshadowing")
	assert_true(discovered_targets.has(11), "NPC conversations unlocked Volume 11 foreshadowing")
	assert_true(int(signal_count["n"]) >= test_npcs.size(), "foreshadowing_clue_discovered emitted for newly unlocked clues")
	assert_eq(lc.get_discovered_foreshadowing_summary().size(), lc.discovered_clues.size(), "summary matches discovered_clues count")

	# VillagerTradeSystem interaction-only greeting & trade foreshadowing
	trade.register_villager("npc_trader_tailor", "Tailor Mira", Vector3.ZERO, "tailor")
	var v_sig := {"fired": false, "vol": 0}
	trade.villager_foreshadowing_line.connect(func(_id: String, _spk: String, tvol: int, _ch: String, _ln: String) -> void:
		v_sig["fired"] = true
		v_sig["vol"] = tvol
	)
	var v_clue := trade.get_villager_greeting_with_foreshadowing("npc_trader_tailor", 1)
	assert_true(bool(v_sig["fired"]), "VillagerTradeSystem emits villager_foreshadowing_line on interaction")
	assert_eq(int(v_clue.get("target_volume", 0)), 7, "Tailor trader foreshadows Volume 7 Undying Masquerade")
	var tr_res := trade.execute_trade("npc_trader_tailor", "tl_buy_linen")
	assert_true(bool(tr_res.get("ok", false)), "villager trade succeeds")
	assert_false(String((tr_res.get("foreshadowing", {}) as Dictionary).get("line", "")).is_empty(), "trade result carries brief foreshadowing line")


func test_fallen_characters_memorial_consequences_and_save_roundtrip() -> void:
	var story: StoryAndFactionSystem = track_child(StoryScript.new(), root) as StoryAndFactionSystem
	story._build_campaign_quests_and_achievements()
	var lc: LoreChronicleSystem = story._ensure_lore_chronicle()

	var bonds := lc.get_academy_bonds()
	assert_true(bonds.size() >= 5, "at least 5 named Academy bonds/fallen characters defined across Volumes II-VI")

	var fall_sig := {"fired": false, "id": "", "keepsake": ""}
	story.character_fallen.connect(func(cid: String, _vol: int, _cause: String, ks: String) -> void:
		fall_sig["fired"] = true
		fall_sig["id"] = cid
		fall_sig["keepsake"] = ks
	)

	# Completing act1_20 triggers Kaelen 'Jae-Min' Vance's canonical Volume II fall
	assert_false(story.is_character_fallen("student_kaelen_vance"), "Kaelen Vance starts alive")
	story.complete_main_mission("act1_20", null)
	assert_true(bool(fall_sig["fired"]), "character_fallen signal fired on act1_20")
	assert_true(story.is_character_fallen("student_kaelen_vance"), "Kaelen Vance recorded as fallen")
	assert_true(story.is_character_fallen("npc_student_kaelen"), "alias lookup recognizes Kaelen Vance as fallen")
	assert_false(String(fall_sig["keepsake"]).is_empty(), "fallen character grants a keepsake")

	# Surviving NPC reacts with memorial dialogue override once Vance falls
	var sylva_clue := lc.get_npc_foreshadowing_line("npc_sylva", 2)
	assert_true(String(sylva_clue.get("memorial_line", "")).contains("Vance"), "Ranger Sylva shifts dialogue to honor fallen Kaelen Vance")

	# Explicit record_character_death for Sera Lin
	story.record_character_death("prodigy_sera_lin", 6, "Locked the First-Epoch Astral Seal.", "Sera's Ink-Stained Restricted Key")
	var memorials := story.get_memorial_entries()
	assert_eq(memorials.size(), 2, "Dawnspire Memorial Alcove records both fallen characters")

	# Save/Load round-trip preserves fallen_characters and discovered_clues
	var saved := story.to_save_dict()
	var restored: StoryAndFactionSystem = track_child(StoryScript.new(), root) as StoryAndFactionSystem
	restored._build_campaign_quests_and_achievements()
	restored.from_save_dict(saved)
	assert_true(restored.is_character_fallen("student_kaelen_vance"), "save round-trip preserves Kaelen Vance fall")
	assert_true(restored.is_character_fallen("prodigy_sera_lin"), "save round-trip preserves Sera Lin fall")
	assert_eq(restored.get_memorial_entries().size(), 2, "save round-trip preserves Memorial Alcove entries")
	assert_gt(restored._ensure_lore_chronicle().discovered_clues.size(), 0, "save round-trip preserves discovered foreshadowing clues")


func test_zero_banned_ip_tokens_across_all_lore_and_narrative_files() -> void:
	# Construct banned token patterns dynamically so this test file itself contains zero banned literals.
	var token_parts: Array = [
		["Mor", "etti"], ["Kl", "ein"], ["Am", "on"], ["Aur", "mir"], ["Sonia", "thrym"],
		["Lil", "ith"], ["Fleg", "rea"], ["Greg", "race"], ["Farb", "auti"], ["Kvas", "tir"],
		["Anke", "welt"], ["Back", "lund"], ["Lord of ", "Mysteries"], ["Bey", "onder"],
		["Lo", "TM"], ["Sef", "irah"], ["Tarot ", "Club"], ["Tin", "gen"], ["Ever", "night"],
		["Zara", "tul"], ["True ", "Creator"], ["Ros", "elle"],
		["Hog", "warts"], ["Volde", "mort"], ["Harry ", "Potter"],
	]
	var pattern_parts: Array[String] = []
	for p in token_parts:
		pattern_parts.append(String(p[0]) + String(p[1]))
	var regex := RegEx.new()
	var err := regex.compile("(?i)\\b(" + "|".join(PackedStringArray(pattern_parts)) + ")\\b")
	assert_eq(err, OK, "banned-token regex compiled cleanly")

	var target_files: Array[String] = [
		"res://data/taros_saga_lore.json",
		"res://scripts/systems/lore_chronicle_system.gd",
		"res://scripts/systems/story_and_faction_system.gd",
		"res://scripts/systems/dialogue_and_voice_system.gd",
		"res://scripts/systems/villager_trade_system.gd",
		"res://docs/TAROS_SAGA_PLOT_AND_FORESHADOWING.md",
	]
	var violations: Array[String] = []
	for fp in target_files:
		assert_true(FileAccess.file_exists(fp), "deliverable file exists: %s" % fp)
		var f := FileAccess.open(fp, FileAccess.READ)
		if f == null:
			violations.append("could not open " + fp)
			continue
		var txt := f.get_as_text()
		f.close()
		var m := regex.search(txt)
		if m != null:
			violations.append("%s matched banned token '%s'" % [fp, m.get_string()])

	assert_true(violations.is_empty(), "0 banned IP tokens across all lore/narrative files (violations: %s)" % [", ".join(PackedStringArray(violations))])
