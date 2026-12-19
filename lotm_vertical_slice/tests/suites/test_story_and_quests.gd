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
