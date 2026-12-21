extends TarosTestSuite

const StoryScript := preload("res://scripts/systems/story_and_faction_system.gd")

const THRESHOLD_KEYS: Array[String] = [
	"level", "arm_stage", "skill_nodes", "keystones", "weapon", "shrine", "haki_obs", "haki_arm",
]

var story: Node = null


func suite_name() -> String:
	return "story_and_quests"


func before_each() -> void:
	story = track_node(StoryScript.new())
	story._build_campaign_quests_and_achievements()


func _satisfy_quest(s: Node, qid: String) -> void:
	var trig: Array = StoryScript.QUEST_TRIGGERS[qid] as Array
	var key: String = String(trig[0])
	var n: int = int(trig[1])
	if key.begins_with("visit:") or key in THRESHOLD_KEYS:
		s.set_stat_max(key, n)
	else:
		s.notify(key, n)


func test_campaign_quests_have_unique_ids_valid_triggers_and_achievements() -> void:
	assert_gt(float(story.main_missions.size()), 0.0, "main campaign contains missions")
	assert_gt(float(story.side_quests.size()), 0.0, "campaign includes side quests")

	var seen_ids: Dictionary = {}
	var bad_quests: Array[String] = []
	for m_var in story.main_missions:
		var m: Dictionary = m_var as Dictionary
		var qid: String = String(m.get("id", ""))
		if qid.is_empty() or seen_ids.has(qid):
			bad_quests.append("duplicate/empty id: " + qid)
		seen_ids[qid] = true
		if String(m.get("title", "")).is_empty():
			bad_quests.append(qid + ": empty title")
		if not story.achievements.has("ach_" + qid):
			bad_quests.append(qid + ": missing achievement")
		if not StoryScript.QUEST_TRIGGERS.has(qid):
			bad_quests.append(qid + ": missing trigger")
		else:
			var trig: Array = StoryScript.QUEST_TRIGGERS[qid] as Array
			if trig.size() < 2 or String(trig[0]).is_empty() or int(trig[1]) < 1:
				bad_quests.append(qid + ": invalid trigger spec")

	for q_var in story.side_quests:
		var q: Dictionary = q_var as Dictionary
		var sid: String = String(q.get("id", ""))
		if sid.is_empty() or seen_ids.has(sid):
			bad_quests.append("duplicate/empty side id: " + sid)
		seen_ids[sid] = true
		if not story.achievements.has("ach_" + sid):
			bad_quests.append(sid + ": missing side achievement")

	assert_true(bad_quests.is_empty(), "all quests have unique IDs, valid triggers, and achievements: " + ", ".join(PackedStringArray(bad_quests)))


func test_full_campaign_unlocks_tinkertown_and_final_achievement() -> void:
	var act1_total: int = 0
	var act2_total: int = 0
	for m_var in story.main_missions:
		var qid: String = String((m_var as Dictionary).get("id", ""))
		if qid.begins_with("act1_"):
			act1_total += 1
		elif qid.begins_with("act2_"):
			act2_total += 1

	assert_false(story.is_tinkertown_story_unlocked(), "Tinkertown starts locked before Act I completion")
	for i in range(act1_total):
		_satisfy_quest(story, "act1_%02d" % (i + 1))

	assert_eq(story.get_act1_completed_count(), act1_total, "Act I completes all missions via triggers")
	assert_true(story.is_tinkertown_story_unlocked(), "Tinkertown unlocks once Act I finishes")

	for i in range(act2_total):
		_satisfy_quest(story, "act2_%02d" % (i + 1))

	assert_eq(story.get_act2_completed_count(), act2_total, "Act II completes all missions via triggers")
	var final_ach: Dictionary = story.achievements.get("ach_act2_%02d" % act2_total, {}) as Dictionary
	assert_true(bool(final_ach.get("unlocked", false)), "final Act II quest unlocks its achievement")


func test_act2_quests_stay_soft_gated_during_act1() -> void:
	story.notify("talk:npc_orin", 1)
	story.notify("forge", 5)
	assert_eq(story.get_act2_completed_count(), 0, "Act II objectives do not complete before Act I finishes")


func test_story_save_round_trip_preserves_quests_achievements_and_stats() -> void:
	for i in range(5):
		_satisfy_quest(story, "act1_%02d" % (i + 1))
	story.unlock_achievement("first_blood")
	var saved: Dictionary = story.to_save_dict()

	var restored: Node = track_node(StoryScript.new())
	restored._build_campaign_quests_and_achievements()
	restored.from_save_dict(saved)

	assert_eq(restored.get_act1_completed_count(), story.get_act1_completed_count(), "save round-trip preserves Act I quest count")
	var ach: Dictionary = restored.achievements.get("first_blood", {}) as Dictionary
	assert_true(bool(ach.get("unlocked", false)), "save round-trip preserves unlocked achievements")
	assert_eq(int(restored.get_stat("torch")), int(story.get_stat("torch")), "save round-trip preserves quest stat counters")


func test_guild_bounty_payouts_save_roundtrip_and_reset() -> void:
	var GuildScript := preload("res://scripts/systems/guild_system.gd")
	var BountyPanelScript := preload("res://scripts/ui/guild_bounty_panel.gd")
	var ProgScript := preload("res://scripts/systems/progression_system.gd")
	var CombatScript := preload("res://scripts/systems/combat_and_crafting.gd")

	var guild: Node = track_node(GuildScript.new())
	var prog: Node = track_node(ProgScript.new())
	var combat: Node = track_node(CombatScript.new())
	var panel: Node = track_node(BountyPanelScript.new())
	panel.progression = prog
	panel.bind_system(guild, combat, null)

	var bid: String = "bounty_whisperwoods_hunt"
	assert_true(bool((guild.accept_bounty(bid) as Dictionary).get("ok", false)), "bounty accepted")
	guild.record_progress(bid, 5)
	var gold_before: int = int(prog.gold_pounds)
	var claim_res: Dictionary = panel.claim_bounty_by_id(bid)
	assert_true(bool(claim_res.get("ok", false)), "GuildBountyPanel claims ready bounty")
	assert_gt(float(prog.gold_pounds), float(gold_before), "bounty claim pays out real gold pounds")
	assert_gt(float(int(claim_res.get("gold_awarded", 0))), 0.0, "claim result reports gold_awarded")

	var saved_guild: Dictionary = guild.to_save_dict()
	var guild_restored: Node = track_node(GuildScript.new())
	guild_restored.from_save_dict(saved_guild)
	assert_true(guild_restored.get_completed_bounty_ids().has(bid), "guild save round-trip preserves completed bounty")

	guild_restored.reset_for_new_game()
	assert_true(guild_restored.get_completed_bounty_ids().is_empty(), "guild reset_for_new_game clears completed bounties")


func test_seq0_cauldron_brew_succeeds() -> void:
	var ProgScript := preload("res://scripts/systems/progression_system.gd")
	var CombatScript := preload("res://scripts/systems/combat_and_crafting.gd")
	var prog: Node = track_node(ProgScript.new())
	var combat: Node = track_node(CombatScript.new())
	prog.pathway = "Chronos Weaver"
	prog.sequence_rank = 0
	combat.add_material("Astral Essence", 1)
	combat.add_material("Moonlight Herb", 1)
	var brew_res: Dictionary = combat.brew_ritual_cauldron_potion(prog)
	assert_true(bool(brew_res.get("ok", false)), "Seq 0 ritual cauldron brew succeeds with Sovereign Astral Elixir")


func test_globe_trotter_waygate_lord_tracking_ordering_and_reset() -> void:
	var ProgScript := preload("res://scripts/systems/progression_system.gd")
	var prog: Node = track_node(ProgScript.new())
	for biome_name: String in StoryScript.CANONICAL_SIX_BIOMES:
		story.record_biome_visit(biome_name, prog)
	var gt_ach: Dictionary = story.achievements.get("globe_trotter", {}) as Dictionary
	assert_true(bool(gt_ach.get("unlocked", false)), "globe_trotter unlocks across all 6 canonical biomes")

	var wl_title: String = String((story.achievements.get("waygate_lord", {}) as Dictionary).get("title", ""))
	var sq17_title: String = String((story.achievements.get("ach_sq_17", {}) as Dictionary).get("title", ""))
	assert_false(wl_title.is_empty(), "waygate_lord has non-empty title")
	assert_true(wl_title != sq17_title, "waygate_lord title is distinct from ach_sq_17")

	assert_true(story.set_tracked_quest("act1_01"), "set_tracked_quest accepts active mission")
	assert_eq(story.tracked_quest_id, "act1_01", "tracked_quest_id updates cleanly")
	var summary: Dictionary = story.get_tracked_quest_summary()
	assert_eq(String(summary.get("id", "")), "act1_01", "get_tracked_quest_summary returns tracked quest id")
	assert_false(String(summary.get("title", "")).is_empty(), "get_tracked_quest_summary includes title")

	var ach_before_mission_flag: Array[bool] = [false]
	story.mission_completed.connect(func(_cat: String, _title: String, _reward: String):
		var a1_ach: Dictionary = story.achievements.get("ach_act1_01", {}) as Dictionary
		ach_before_mission_flag[0] = bool(a1_ach.get("unlocked", false))
	)
	_satisfy_quest(story, "act1_01")
	assert_true(ach_before_mission_flag[0], "ach_<qid> is already unlocked before mission_completed emits")

	story.reset_for_new_game()
	assert_eq(story.get_act1_completed_count(), 0, "reset_for_new_game resets Act I quest count")
	assert_eq(story.tracked_quest_id, "", "reset_for_new_game clears tracked_quest_id")

