class_name StoryAndFactionSystem
extends Node

## Expanded Two-Act Campaign, Optional Side Quests & 140 Achievements:
## - Act I: The Shattered Deck — 40 Main Quests (act1_01 .. act1_40) leading up to Tinkertown
## - Act II: The Gears of Tinkertown — 40 Main Quests (act2_01 .. act2_40) continuation
## - 20 Optional Side Quests (sq_01 .. sq_20) — NOT required for story progression; Free Roam is always open!
## - EVERY Quest (all 80 Main + 20 Side = 100) automatically unlocks its own dedicated Achievement,
##   plus 40 Minecraft-style action/carrying achievements = 140 Total Achievements!
## - Random Race Favorability (-35 to +35) & Neutral Banner System

signal achievement_unlocked(title: String, desc: String)
signal mission_completed(category: String, title: String, reward_text: String)
signal favorability_changed()
signal story_notice(msg: String)

var race_favorability: Dictionary = {}
var neutral_banner_owned: bool = false
var neutral_banner_active: bool = false
var talked_npcs: Dictionary = {}
var visited_biomes: Dictionary = {}
var seen_cutscenes: Dictionary = {}

# Legacy ID aliases so all existing gameplay hooks seamlessly advance the 80-Quest Main Campaign & 20 Side Quests
const MISSION_ALIASES := {
	"m1_awaken": "act1_01",
	"m2_arm": "act1_02",
	"m3_tinkertown": "act2_01",
	"m4_boss": "act2_40",
	"m5_whisperwoods": "act1_15",
	"m6_desert": "act1_25",
	"m7_tundra": "act1_35",
	"m8_oni_hunt": "act2_25",
	"m9_kraken": "act2_32",
	"m10_ascension": "act2_38",
	"sm_harbor": "sq_01",
	"sm_forge": "sq_02",
	"sm_banner": "sq_03",
	"sm_steam_car": "sq_04",
	"sm_whisper_guide": "sq_05",
	"sm_desert_guide": "sq_06",
	"sm_tundra_guide": "sq_07",
	"sm_clockwork_tour": "sq_08",
	"sm_potion_brew": "sq_09",
	"sm_duelist": "sq_10",
	"sm_sea_serpent": "sq_11",
	"sm_oni_mask": "sq_12",
	"sq_slay3": "sq_13",
	"sq_slay10": "sq_14",
	"sq_slay25": "sq_15",
	"sq_waygates": "sq_16",
	"sq_all_waygates": "sq_17",
	"sq_anchor": "sq_18",
	"sq_talk5": "sq_19",
	"sq_talk12": "sq_20",
	"sq_duel3": "sq_10",
	"sq_torpor3": "sq_12"
	# NOTE: Removed faulty legacy aliases (sq_parry3 -> sq_14, sq_dodge5 -> sq_13, sq_forge3 -> sq_02,
	# sq_biomes3/6 -> waygate quests) which wrongly advanced unrelated kill/waygate/forge quests.
}

# === DATA-DRIVEN MAIN QUEST TRIGGERS ===
# Each main quest = [stat_key, required_amount]. The story advances sequentially per Act:
# the CURRENT quest completes as soon as its stat reaches the requirement (earlier progress counts),
# except "talk:" triggers, which must happen while that quest is active (baseline snapshot).
# Act II is SOFT-GATED: free roam stays open, but Act II quests only advance after 40/40 Act I.
const QUEST_TRIGGERS := {
	# --- ACT I ---
	"act1_01": ["shrine", 1],                       "act1_02": ["weapon", 1],
	"act1_03": ["torch", 1],                        "act1_04": ["talks", 2],
	"act1_05": ["talk:npc_archivist", 1],           "act1_06": ["kills", 1],
	"act1_07": ["talk:npc_forgemaster", 1],         "act1_08": ["journal", 1],
	"act1_09": ["kill:Alley_Gargoyle", 1],          "act1_10": ["talk:npc_oracle", 1],
	"act1_11": ["skill_nodes", 1],                  "act1_12": ["kills", 3],
	"act1_13": ["visit:Emerald Whisperwoods", 1],   "act1_14": ["kill:Thorn_Raptor", 1],
	"act1_15": ["talk:npc_sylva", 1],               "act1_16": ["kill:Glimmer_Stag", 1],
	"act1_17": ["kill:Canopy_Stalker", 1],          "act1_18": ["kill:Emerald_Mantis", 1],
	"act1_19": ["kill:Forest_Wyrm", 1],             "act1_20": ["waygates", 1],
	"act1_21": ["haki_arm", 1],                     "act1_22": ["haki_obs", 1],
	"act1_23": ["visit:Sunscorch Desert", 1],       "act1_24": ["kills", 6],
	"act1_25": ["talk:npc_tariq", 1],               "act1_26": ["kill:Dune_Carapace", 1],
	"act1_27": ["kill:Sunscale_Scorpion", 1],       "act1_28": ["kill:Sandstorm_Scarab", 1],
	"act1_29": ["kill:Mirage_Serpent", 1],          "act1_30": ["kill:Solar_Basilisk", 1],
	"act1_31": ["visit:Frostpeak Tundra", 1],       "act1_32": ["kill:Frost_Direwolf", 1],
	"act1_33": ["kill:Glacial_Mammoth", 1],         "act1_34": ["kill:Rime_Drake", 1],
	"act1_35": ["talk:npc_bjorn", 1],               "act1_36": ["kill:Cryo_Wraith", 1],
	"act1_37": ["kill:Permafrost_Beetle", 1],       "act1_38": ["ping", 1],
	"act1_39": ["kill:Clockwork_Stalker", 1],       "act1_40": ["visit:Tinkertown Clockwork District", 1],
	# --- ACT II ---
	"act2_01": ["talk:npc_orin", 1],                "act2_02": ["forge", 2],
	"act2_03": ["visit:Ironspire Metropolis", 1],   "act2_04": ["talk:npc_tilda", 1],
	"act2_05": ["talk:npc_vane", 1],                "act2_06": ["kill:Clockwork_Stalker", 2],
	"act2_07": ["kill:Steam_Sentinel", 1],          "act2_08": ["steam_car", 1],
	"act2_09": ["forge_rare", 1],                   "act2_10": ["kills", 15],
	"act2_11": ["parry", 1],                        "act2_12": ["kill:Alley_Gargoyle", 2],
	"act2_13": ["arm_stage", 2],                    "act2_14": ["visit:Harbor of Dawn", 1],
	"act2_15": ["talk:npc_captain", 1],             "act2_16": ["kill:Tide_Snapper", 1],
	"act2_17": ["talk:npc_rell", 1],                "act2_18": ["ship", 1],
	"act2_19": ["talk:npc_isolde", 1],              "act2_20": ["dodge", 3],
	"act2_21": ["kill:Oni_Hanpon", 1],              "act2_22": ["special_drop", 3],
	"act2_23": ["kill:Oni_Tennen_Suit", 1],         "act2_24": ["duel", 1],
	"act2_25": ["torpor", 1],                       "act2_26": ["visit:Obsidian Ashlands", 1],
	"act2_27": ["waygates", 3],                     "act2_28": ["kill:Cinder_Moth", 1],
	"act2_29": ["kill:Ash_Wyvern", 1],              "act2_30": ["kill:Magma_Golem", 1],
	"act2_31": ["kill:Obsidian_Oni", 1],            "act2_32": ["kill:Sea_Serpent", 1],
	"act2_33": ["kill:Reef_Leviathan", 1],          "act2_34": ["kill:Abyssal_Kraken", 1],
	"act2_35": ["skill_nodes", 6],                  "act2_36": ["forge", 4],
	"act2_37": ["level", 10],                       "act2_38": ["brew", 1],
	"act2_39": ["keystones", 1],                    "act2_40": ["kill:Alpha_Taros_Rex", 1]
}

var main_missions: Array[Dictionary] = [] # 80 Main Quests (40 Act I + 40 Act II)
var side_quests: Array[Dictionary] = []   # 20 Optional Side Quests (not required for progression)
var achievements: Dictionary = {}         # 140 Total Achievements (100 Quest + 40 Minecraft-style)
var quest_stats: Dictionary = {}          # stat_key -> int (kills, talk:npc_x, visit:Biome, forge, ...)
var quest_baselines: Dictionary = {}      # quest_id -> stat value snapshot when the quest became active
var _gate_notice_shown: bool = false
var skill_tree: SkillTreeSystem = null

func _ready() -> void:
	_build_campaign_quests_and_achievements()
	roll_world_race_favorability()

func _build_campaign_quests_and_achievements() -> void:
	main_missions.clear()
	side_quests.clear()
	achievements.clear()

	# === ACT I: THE SHATTERED DECK (40 MAIN QUESTS BEFORE TINKERTOWN) ===
	var act1_titles: Array[String] = [
		"Touch the Unwritten Card", "Tools of the Fifth Epoch", "Lanterns of Dawnlight", "Whispers in the Plaza",
		"The Archivist's Ledger", "First Blood Beyond the Wall", "The Forgemaster's Spark", "Ledger of Standing",
		"Echoes of the Alley", "The Oracle's Three Cards", "Path of the Unbound", "Skirmish at the River",
		"Scouting the Whisperwoods", "Tracks of the Thorn Raptor", "Council with Ranger Sylva", "The Glimmer Stag's Trail",
		"Canopy Ambush", "Emerald Mantis Carapace", "Heart of the Forest Wyrm", "First Waygate Ignition",
		"Master Kenji's Iron Fist", "Seer Kora's Inner Eye", "March to Sunscorch", "Sands of the Red Mesa",
		"Council with Nomad Tariq", "Carapace of the Dunes", "Venom of the Sunscale", "Scarab Swarm",
		"Mirage in the Heat", "Eye of the Solar Basilisk", "Ascent to Frostpeak", "Howl of the Direwolf",
		"Tusk of the Glacial Mammoth", "Wings of the Rime Drake", "Council with Frostwarden Bjorn", "Lantern of the Cryo Wraith",
		"Shell of the Permafrost", "Signals from the Southeast", "The Brass Border Gate", "Road to Tinkertown"
	]
	for i in range(40):
		var qid := "act1_%02d" % (i + 1)
		var qtitle := act1_titles[i]
		main_missions.append({
			"id": qid, "act": "Act I: Pre-Tinkertown (%d/40)" % (i + 1),
			"title": qtitle, "desc": "Act I Main Quest #%d — %s. Objective: %s (Free Roam always open)." % [i + 1, qtitle, get_objective_text(qid)],
			"done": false, "xp": 50 + i * 4, "gold": 35 + i * 3
		})
		achievements["ach_" + qid] = {
			"title": "Act I #%02d: %s" % [i + 1, qtitle],
			"desc": "Completed Act I Main Quest #%d (%s)." % [i + 1, qtitle],
			"unlocked": false
		}

	# === ACT II: THE GEARS OF TINKERTOWN (40 MAIN QUESTS CONTINUATION) ===
	var act2_titles: Array[String] = [
		"The Brass Rebellion", "Machinist Orin's Blueprint", "Steam-Pipes of the Spire", "Clocksmith Tilda's Calipers",
		"Inventor Vane's Astral Coil", "Rogue Clockwork Stalkers", "The Sentinel Perimeter", "Overpressure Valve",
		"Sparks in the Foundry", "The Missing Mainspring", "Conduit Sabotage", "Alley Gargoyle Perch",
		"Echoes of the Clockwork Bell", "Harbor Supply Line", "Captain Thorne's Manifest", "Tide Snapper Patrol",
		"Quartermaster Rell's Ledger", "Lighthouse Beacon", "Navigator Isolde's Chart", "Shadows in Tinkertown",
		"Mask of Oni Hanpon", "The Cursed Talisman", "Armor of the Tennen Suit", "Duel of the Brass Courtyard",
		"Exorcising the Oni", "March into the Ashlands", "Basalt Ridge Outpost", "Swarm of Cinder Moths",
		"Breath of the Ash Wyvern", "Heart of the Magma Golem", "Obsidian Oni Vanguard", "Abyssal Serpent of the Reef",
		"Wrath of the Reef Leviathan", "Depths of the Kraken", "The Stolen Taros Shard", "Forging the Conduit Key",
		"Stabilizing the Gear-Spire", "Sequence Ascension Ritual", "The Day Has Come", "Shatter the Alpha Tyrant"
	]
	for i in range(40):
		var qid := "act2_%02d" % (i + 1)
		var qtitle := act2_titles[i]
		main_missions.append({
			"id": qid, "act": "Act II: Tinkertown (%d/40)" % (i + 1),
			"title": qtitle, "desc": "Act II Main Quest #%d — %s. Objective: %s." % [i + 1, qtitle, get_objective_text(qid)],
			"done": false, "xp": 90 + i * 5, "gold": 60 + i * 4
		})
		achievements["ach_" + qid] = {
			"title": "Act II #%02d: %s" % [i + 1, qtitle],
			"desc": "Completed Act II Tinkertown Main Quest #%d (%s)." % [i + 1, qtitle],
			"unlocked": false
		}

	# === 20 OPTIONAL SIDE QUESTS (NOT REQUIRED FOR PROGRESSION; FREE ROAM ALWAYS OPEN) ===
	var sq_defs := [
		{"id": "sq_01", "title": "Sails of Dawn",             "desc": "Board and sail a Galleon Ship at Harbor of Dawn [E].",            "target": 1},
		{"id": "sq_02", "title": "Master of the Seventy-Two", "desc": "Forge a Rare or higher weapon at the Realistic Forge [E].",       "target": 1},
		{"id": "sq_03", "title": "The Unbound Accord",        "desc": "Acquire and raise the Neutral Banner from Merchant Amara.",       "target": 1},
		{"id": "sq_04", "title": "Ironspire Roadrunner",      "desc": "Board and drive a Victorian Steam-Car [E].",                      "target": 1},
		{"id": "sq_05", "title": "Secrets of the Library",    "desc": "Speak with Archivist Maren or Oracle Sybil [E].",                 "target": 1},
		{"id": "sq_06", "title": "Caravan Rumors",            "desc": "Speak with Barkeep Doren or Constable Bram [E].",                 "target": 1},
		{"id": "sq_07", "title": "Lighthouse Watch",          "desc": "Speak with Navigator Isolde or Quartermaster Rell [E].",          "target": 1},
		{"id": "sq_08", "title": "Gears & Waygates",          "desc": "Speak with Clocksmith Tilda or Inventor Vane in Tinkertown [E].", "target": 1},
		{"id": "sq_09", "title": "Alchemist's Apprentice",    "desc": "Brew a Sequence Potion at Alchemist Vesper's Cauldron [E].",      "target": 1},
		{"id": "sq_10", "title": "Trial by Combat",           "desc": "Win a 1v1 Duel via /duel start.",                                 "target": 1},
		{"id": "sq_11", "title": "Trophy Hunter",             "desc": "Loot and carry any Unique Special Creature Drop.",                "target": 1},
		{"id": "sq_12", "title": "Torpor Specialist",         "desc": "Knock a wild creature unconscious with ARK Torpor buildup.",      "target": 1},
		{"id": "sq_13", "title": "Cull the Wilds I",          "desc": "Defeat 3 creatures of any classification.",                       "target": 3},
		{"id": "sq_14", "title": "Cull the Wilds II",         "desc": "Defeat 10 creatures across the six biomes.",                      "target": 10},
		{"id": "sq_15", "title": "Apex Exterminator",         "desc": "Defeat 25 creatures across the realm.",                           "target": 25},
		{"id": "sq_16", "title": "Waygate Cartographer I",    "desc": "Discover 3 Astral Waygates.",                                     "target": 3},
		{"id": "sq_17", "title": "Waygate Sovereign",         "desc": "Discover 6 Astral Waygates.",                                     "target": 6},
		{"id": "sq_18", "title": "Astral Surveyor",           "desc": "Place a Personal Astral Anchor [U].",                             "target": 1},
		{"id": "sq_19", "title": "Voices of the Realm I",     "desc": "Speak with 5 different Voiced NPCs [E].",                         "target": 5},
		{"id": "sq_20", "title": "Voices of the Realm II",    "desc": "Speak with 12 different Voiced NPCs [E].",                        "target": 12}
	]
	for i in range(sq_defs.size()):
		var sd: Dictionary = sq_defs[i]
		var qid := String(sd["id"])
		side_quests.append({
			"id": qid, "title": sd["title"], "desc": sd["desc"],
			"progress": 1 if qid in ["sq_16", "sq_17"] else 0, "target": int(sd["target"]),
			"done": false, "xp": 65 + i * 8, "gold": 45 + i * 6
		})
		achievements["ach_" + qid] = {
			"title": "Side Quest #%02d: %s" % [i + 1, sd["title"]],
			"desc": "Completed optional Side Quest: %s." % sd["title"],
			"unlocked": false
		}

	# === 40 MINECRAFT-STYLE ACTION & CARRYING ACHIEVEMENTS ===
	var extra_achs := {
		"taking_inventory":  {"title": "Taking Inventory",          "desc": "Open your Stats & Gear menu [Tab]."},
		"armed_and_ready":   {"title": "Armed & Ready",             "desc": "Acquire and carry a Weapon in Slot [2]."},
		"hooked_in":         {"title": "Hooked In!",                "desc": "Acquire and carry a Grappling Hook in Slot [3]."},
		"torchbearer":       {"title": "Let There Be Light",        "desc": "Carry and ignite your Handheld Torch [T]."},
		"cartographer_ping": {"title": "Mark the Spot",             "desc": "Place a 3D Holographic Ping [P]."},
		"new_perspective":   {"title": "A New Perspective",         "desc": "Switch Minecraft Camera Perspectives [F5]."},
		"tinkerer_settings": {"title": "Fine-Tuned",                "desc": "Open the Roblox/Minecraft Settings Menu [O]."},
		"story_reader":      {"title": "Chronicle Keeper",          "desc": "Open your Story Journal [J]."},
		"command_architect": {"title": "Command Architect",         "desc": "Execute your first Slash Command [/]."},
		"neutral_envoy":     {"title": "Voice of the Accord",       "desc": "Carry and raise the Neutral Banner."},
		"tinkertown":        {"title": "Tinkertown Pioneer",        "desc": "Enter Tinkertown Clockwork District."},
		"into_the_woods":    {"title": "Into the Whisperwoods",     "desc": "Set foot in Emerald Whisperwoods."},
		"desert_nomad":      {"title": "Sunscorch Nomad",           "desc": "Set foot in Sunscorch Desert."},
		"frost_walker":      {"title": "Frostpeak Walker",          "desc": "Set foot in Frostpeak Tundra."},
		"ashland_voyager":   {"title": "Ashland Voyager",           "desc": "Set foot in Obsidian Ashlands."},
		"harbor_explorer":   {"title": "Harbor of Dawn",            "desc": "Arrive at the coastal Harbor of Dawn."},
		"globe_trotter":     {"title": "Master of Six Biomes",      "desc": "Discover all 6 distinct Biomes."},
		"waygate_lord":      {"title": "Waygate Sovereign",         "desc": "Ignite 3 or more Astral Waygates."},
		"sea_captain":       {"title": "Captain of the Endless Sea","desc": "Board and sail a Galleon Ship [E]."},
		"road_baron":        {"title": "Steam-Car Baron",           "desc": "Board and drive a Victorian Steam-Car [E]."},
		"first_blood":       {"title": "First Blood",               "desc": "Defeat your first wild creature."},
		"monster_hunter":    {"title": "Monster Hunter",            "desc": "Defeat 10 creatures across the realm."},
		"perfect_dodge":     {"title": "Untouchable",               "desc": "Trigger a Perfect Dodge with i-frames [Q]."},
		"shield_break":      {"title": "Guard Shatterer",           "desc": "Shatter an enemy's Arcane Guard Shield."},
		"master_parry":      {"title": "Not Today!",                "desc": "Land a Critical Parry [F] against an incoming strike."},
		"tranquilizer":      {"title": "Lights Out!",               "desc": "Knock out a creature with ARK Torpor buildup."},
		"trophy_carrier":    {"title": "Trophy Collector",          "desc": "Carry a Unique Special Creature Drop in your inventory."},
		"oni_slayer":        {"title": "Oni Exorcist",              "desc": "Defeat Oni Hanpon, Oni Tennen Suit, or Obsidian Oni."},
		"serpent_tamer":     {"title": "Serpent Slayer",            "desc": "Defeat a Sea Serpent or Reef Leviathan."},
		"apex_predator":     {"title": "Apex Slayer",               "desc": "Defeat an Alpha Boss (Alpha Taros Rex / Abyssal Kraken)."},
		"duel_victor":       {"title": "First Duel Victory",        "desc": "Win a 1v1 Duel via /duel start."},
		"duel_champion":     {"title": "Grand Duelist",             "desc": "Win 3 1v1 Duels."},
		"fate_sealed":       {"title": "Fate Sealed",               "desc": "Awaken a random Arcane Path at an Unknown Shrine."},
		"alchemist_brew":    {"title": "Master Brewer",             "desc": "Brew a Sequence Potion at the Ritual Cauldron [E]."},
		"forge_master":      {"title": "Anvil Virtuoso",            "desc": "Forge an Epic, Legendary, or Mythic weapon."},
		"gem_hunter":        {"title": "Rare Bloodline Gem",        "desc": "Obtain a rare Race Gem from combat."},
		"level_5":           {"title": "Rising Legend",             "desc": "Reach Character Level 5."},
		"level_10":          {"title": "Seasoned Hero",             "desc": "Reach Character Level 10."},
		"social_butterfly":  {"title": "Friend of the Plaza",       "desc": "Speak with 5 different Voiced NPCs."},
		"creative_wings":    {"title": "Skybound Architect",        "desc": "Take flight in Creative Mode."}
	}
	for k in extra_achs.keys():
		achievements[k] = {"title": extra_achs[k]["title"], "desc": extra_achs[k]["desc"], "unlocked": false}

func get_act1_completed_count() -> int:
	var c := 0
	for m in main_missions:
		if String(m["id"]).begins_with("act1_") and bool(m["done"]):
			c += 1
	return c

func get_act2_completed_count() -> int:
	var c := 0
	for m in main_missions:
		if String(m["id"]).begins_with("act2_") and bool(m["done"]):
			c += 1
	return c

func is_tinkertown_story_unlocked() -> bool:
	return get_act1_completed_count() >= 40

func roll_world_race_favorability() -> void:
	race_favorability.clear()
	for r in GameCatalog.RACE_WEIGHTS:
		var rname := String(r["name"])
		race_favorability[rname] = randi_range(-35, 35)
	favorability_changed.emit()

func shift_race_favorability(race_name: String, delta_val: int) -> void:
	var cur := int(race_favorability.get(race_name, 0))
	race_favorability[race_name] = clampi(cur + delta_val, -40, 40)
	favorability_changed.emit()

func get_effective_favorability(race_name: String) -> int:
	if neutral_banner_active:
		return 0
	return int(race_favorability.get(race_name, 0))

func get_favorability_label(race_name: String) -> String:
	if neutral_banner_active:
		return "Neutral (Banner Active · 0%)"
	var val := int(race_favorability.get(race_name, 0))
	if val >= 18: return "Honored (%+d)" % val
	if val >= 5:  return "Favored (%+d)" % val
	if val <= -18: return "Distrusted (%+d)" % val
	if val <= -5:  return "Wary (%+d)" % val
	return "Neutral (%+d)" % val

func get_trade_price(base_price: int, race_name: String) -> int:
	var fav := get_effective_favorability(race_name)
	var mult := clampf(1.0 - (float(fav) * 0.0065), 0.78, 1.28)
	if skill_tree:
		mult *= skill_tree.get_merchant_discount_mult()
	return maxi(10, int(round(float(base_price) * mult)))

func buy_neutral_banner(progression: ProgressionSystem) -> Dictionary:
	if neutral_banner_owned:
		neutral_banner_active = not neutral_banner_active
		favorability_changed.emit()
		return {"ok": true, "message": "Neutral Banner: %s" % ("RAISED (Trade Neutralized)" if neutral_banner_active else "LOWERED")}
	if progression.gold_pounds < 45:
		return {"ok": false, "message": "Need 45g to buy the Neutral Banner."}
	progression.gold_pounds -= 45
	neutral_banner_owned = true
	neutral_banner_active = true
	progression.stats_changed.emit()
	favorability_changed.emit()
	complete_side_mission("sm_banner", progression)
	unlock_achievement("neutral_envoy")
	return {"ok": true, "message": "Acquired & Raised Neutral Banner! Racial trade bias is now neutralized (1.0x prices)."}

func record_npc_talk(npc_id: String, progression: ProgressionSystem) -> void:
	if not talked_npcs.has(npc_id):
		talked_npcs[npc_id] = true
		advance_side_quest("sq_talk5", 1, progression)
		advance_side_quest("sq_talk12", 1, progression)
		if talked_npcs.size() >= 5:
			unlock_achievement("social_butterfly")
	match npc_id:
		"npc_archivist", "npc_oracle": complete_side_mission("sm_whisper_guide", progression)
		"npc_barkeep", "npc_constable": complete_side_mission("sm_desert_guide", progression)
		"npc_isolde", "npc_rell": complete_side_mission("sm_tundra_guide", progression)
		"npc_tilda", "npc_vane": complete_side_mission("sm_clockwork_tour", progression)
	notify("talks", 1, progression)
	notify("talk:" + npc_id, 1, progression)

func record_biome_visit(biome_name: String, progression: ProgressionSystem) -> void:
	if not visited_biomes.has(biome_name):
		visited_biomes[biome_name] = true
		if visited_biomes.size() >= 6:
			unlock_achievement("globe_trotter")
	match biome_name:
		"Tinkertown Clockwork District":
			unlock_achievement("tinkertown")
			if not is_tinkertown_story_unlocked() and not _gate_notice_shown:
				_gate_notice_shown = true
				story_notice.emit("Tinkertown's story stirs... Complete all 40 Act I quests (%d/40) to begin Act II. Free roam stays open!" % get_act1_completed_count())
		"Emerald Whisperwoods": unlock_achievement("into_the_woods")
		"Sunscorch Desert": unlock_achievement("desert_nomad")
		"Frostpeak Tundra": unlock_achievement("frost_walker")
		"Obsidian Ashlands": unlock_achievement("ashland_voyager")
		"Harbor of Dawn", "Azure Coast & Sea": unlock_achievement("harbor_explorer")
	set_stat_max("visit:" + biome_name, 1, progression)

# === QUEST STAT ENGINE ===
func notify(stat_key: String, amount: int = 1, progression: ProgressionSystem = null) -> void:
	quest_stats[stat_key] = int(quest_stats.get(stat_key, 0)) + amount
	_advance_story(progression)

func set_stat_max(stat_key: String, value: int, progression: ProgressionSystem = null) -> void:
	## Monotonic stats (level, arm_stage, skill_nodes...) never regress (e.g. after a skill respec).
	if value > int(quest_stats.get(stat_key, 0)):
		quest_stats[stat_key] = value
		_advance_story(progression)

func get_stat(stat_key: String) -> int:
	return int(quest_stats.get(stat_key, 0))

func get_current_quest(act_prefix: String) -> Dictionary:
	for m in main_missions:
		if String(m["id"]).begins_with(act_prefix) and not bool(m["done"]):
			return m
	return {}

func _quest_progress(qid: String) -> int:
	var trig: Array = QUEST_TRIGGERS.get(qid, [])
	if trig.is_empty():
		return 0
	var key := String(trig[0])
	var val := get_stat(key)
	if key.begins_with("talk:"):
		if not quest_baselines.has(qid):
			quest_baselines[qid] = val
		val -= int(quest_baselines[qid])
	return val

func _advance_story(progression: ProgressionSystem) -> void:
	# Loop so several already-satisfied quests chain-complete in order.
	for _guard in range(90):
		var act_prefix := "act1_" if not is_tinkertown_story_unlocked() else "act2_"
		var cur := get_current_quest(act_prefix)
		if cur.is_empty():
			return
		var qid := String(cur["id"])
		var trig: Array = QUEST_TRIGGERS.get(qid, [])
		if trig.is_empty() or _quest_progress(qid) < int(trig[1]):
			return
		complete_main_mission(qid, progression)

func get_objective_text(qid: String) -> String:
	var trig: Array = QUEST_TRIGGERS.get(qid, [])
	if trig.is_empty():
		return "Use /mission complete"
	var key := String(trig[0])
	var n := int(trig[1])
	if key.begins_with("talk:"):
		return "Speak with %s [E]" % key.substr(5).replace("npc_", "").replace("_", " ").capitalize()
	if key.begins_with("visit:"):
		return "Travel to %s" % key.substr(6)
	if key.begins_with("kill:"):
		return "Defeat %s x%d" % [key.substr(5).replace("_", " "), n]
	match key:
		"shrine": return "Awaken a Pathway at an Unknown Shrine [E]"
		"weapon": return "Acquire a Weapon (Merchant or Forge)"
		"torch": return "Ignite your Torch [T]"
		"talks": return "Speak with %d Voiced NPCs [E]" % n
		"kills": return "Defeat %d creatures in total" % n
		"journal": return "Open your Story Journal [J]"
		"skill_nodes": return "Unlock %d Skill Tree node(s) [N]" % n
		"keystones": return "Unlock a KEYSTONE Skill Tree node [N]"
		"waygates": return "Ignite %d new Astral Waygate(s)" % n
		"haki_arm": return "Learn Armament Aura from Master Kenji"
		"haki_obs": return "Learn Observation Aura from Seer Kora"
		"arm_stage": return "Evolve Armament Aura [H] to Stage %d" % n
		"ping": return "Place a Holographic Ping [P]"
		"forge": return "Forge %d weapon(s) in total" % n
		"forge_rare": return "Forge a Rare or better weapon"
		"steam_car": return "Drive a Steam-Car [E]"
		"ship": return "Sail a Galleon Ship [E]"
		"parry": return "Land a Critical Parry [F]"
		"dodge": return "Perform %d Perfect Dodges [Q]" % n
		"special_drop": return "Loot %d Special creature drops" % n
		"duel": return "Win a 1v1 Duel (/duel start)"
		"torpor": return "Knock out a creature with Torpor"
		"level": return "Reach Level %d" % n
		"brew": return "Brew a Sequence Potion at the Cauldron [E]"
	return key

# === SAVE / LOAD ===
func to_save_dict() -> Dictionary:
	var main_done: Array = []
	for m in main_missions:
		if bool(m["done"]): main_done.append(String(m["id"]))
	var side_prog := {}
	for q in side_quests:
		side_prog[String(q["id"])] = [int(q["progress"]), bool(q["done"])]
	var ach_unlocked: Array = []
	for k in achievements.keys():
		if bool(achievements[k]["unlocked"]): ach_unlocked.append(String(k))
	return {
		"main_done": main_done, "side": side_prog, "achievements": ach_unlocked,
		"stats": quest_stats.duplicate(), "baselines": quest_baselines.duplicate(),
		"favorability": race_favorability.duplicate(), "banner_owned": neutral_banner_owned,
		"banner_active": neutral_banner_active, "talked": talked_npcs.duplicate(),
		"visited": visited_biomes.duplicate(), "cutscenes": seen_cutscenes.duplicate()
	}

func _safe_dict(v: Variant) -> Dictionary:
	return (v as Dictionary).duplicate() if v is Dictionary else {}

func from_save_dict(d: Dictionary) -> void:
	# Restores state silently (no XP/gold re-grant, no achievement popups).
	var main_done: Array = d.get("main_done", [])
	for m in main_missions:
		m["done"] = main_done.has(String(m["id"]))
	var side_prog: Dictionary = _safe_dict(d.get("side", {}))
	for q in side_quests:
		var sp_raw = side_prog.get(String(q["id"]), [])
		if sp_raw is Array and (sp_raw as Array).size() == 2:
			var sp := sp_raw as Array
			q["progress"] = int(sp[0])
			q["done"] = bool(sp[1])
	var ach_unlocked: Array = d.get("achievements", [])
	for k in achievements.keys():
		achievements[k]["unlocked"] = ach_unlocked.has(String(k))
	quest_stats = _safe_dict(d.get("stats", {}))
	quest_baselines = _safe_dict(d.get("baselines", {}))
	if d.has("favorability") and d["favorability"] is Dictionary:
		race_favorability = _safe_dict(d["favorability"])
	neutral_banner_owned = bool(d.get("banner_owned", false))
	neutral_banner_active = bool(d.get("banner_active", false))
	talked_npcs = _safe_dict(d.get("talked", {}))
	visited_biomes = _safe_dict(d.get("visited", {}))
	seen_cutscenes = _safe_dict(d.get("cutscenes", {}))
	_prime_current_baselines()
	favorability_changed.emit()

func unlock_achievement(ach_id: String) -> void:
	if not achievements.has(ach_id):
		return
	var a: Dictionary = achievements[ach_id]
	if bool(a["unlocked"]):
		return
	a["unlocked"] = true
	achievement_unlocked.emit(String(a["title"]), String(a["desc"]))

func complete_main_mission(mid: String, progression: ProgressionSystem) -> void:
	var resolved := String(MISSION_ALIASES.get(mid, mid))
	for m in main_missions:
		if String(m["id"]) == resolved and not bool(m["done"]):
			m["done"] = true
			var gold_gain := int(m["gold"])
			if skill_tree:
				gold_gain = int(round(float(gold_gain) * skill_tree.get_quest_duel_gold_mult()))
			if progression:
				progression.add_xp(int(m["xp"]))
				progression.gold_pounds += gold_gain
				progression.stats_changed.emit()
			mission_completed.emit("MAIN QUEST", String(m["title"]), "+%d XP, +%dg" % [m["xp"], gold_gain])
			# Every single quest grants its own dedicated Achievement!
			unlock_achievement("ach_" + resolved)
			_prime_current_baselines()
			if resolved == "act1_40" and is_tinkertown_story_unlocked():
				story_notice.emit("ACT I COMPLETE! Act II: The Gears of Tinkertown has begun.")
			var nxt := get_current_quest("act1_" if not is_tinkertown_story_unlocked() else "act2_")
			if not nxt.is_empty():
				story_notice.emit("NEXT QUEST: %s — %s" % [nxt["title"], get_objective_text(String(nxt["id"]))])

func _prime_current_baselines() -> void:
	# Only the ACTIVE act: Act II talk baselines are taken when Act II actually starts.
	for prefix in ["act1_" if not is_tinkertown_story_unlocked() else "act2_"]:
		var cur := get_current_quest(prefix)
		if cur.is_empty():
			continue
		var qid := String(cur["id"])
		var trig: Array = QUEST_TRIGGERS.get(qid, [])
		if not trig.is_empty() and String(trig[0]).begins_with("talk:") and not quest_baselines.has(qid):
			quest_baselines[qid] = get_stat(String(trig[0]))

func complete_side_mission(smid: String, progression: ProgressionSystem) -> void:
	var resolved := String(MISSION_ALIASES.get(smid, smid))
	advance_side_quest(resolved, 999, progression)

func advance_side_quest(sqid: String, amount: int, progression: ProgressionSystem) -> void:
	var resolved := String(MISSION_ALIASES.get(sqid, sqid))
	for q in side_quests:
		if String(q["id"]) == resolved and not bool(q["done"]):
			q["progress"] = mini(int(q["target"]), int(q["progress"]) + amount)
			if int(q["progress"]) >= int(q["target"]):
				q["done"] = true
				var gold_gain := int(q["gold"])
				if skill_tree:
					gold_gain = int(round(float(gold_gain) * skill_tree.get_quest_duel_gold_mult()))
				if progression:
					progression.add_xp(int(q["xp"]))
					progression.gold_pounds += gold_gain
					progression.stats_changed.emit()
				mission_completed.emit("SIDE QUEST", String(q["title"]), "+%d XP, +%dg" % [q["xp"], gold_gain])
				# Every side quest also grants its own dedicated Achievement!
				unlock_achievement("ach_" + resolved)

func get_active_quest_hud_line() -> String:
	var a1 := get_act1_completed_count()
	var a2 := get_act2_completed_count()
	var prefix := "act1_" if a1 < 40 else "act2_"
	var cur := get_current_quest(prefix)
	if cur.is_empty():
		return "Campaign Complete (Act I %d/40 · Act II %d/40)" % [a1, a2]
	var cqid := String(cur["id"])
	var trig: Array = QUEST_TRIGGERS.get(cqid, ["", 1])
	var target := maxi(1, int(trig[1]))
	return "Quest: %s (%d/%d) — %s" % [String(cur["title"]), mini(_quest_progress(cqid), target), target, get_objective_text(cqid)]

func get_journal_summary(race_name: String) -> String:
	var lines: Array[String] = []
	var a1 := get_act1_completed_count()
	var a2 := get_act2_completed_count()
	var sq_done := 0
	for q in side_quests:
		if bool(q["done"]): sq_done += 1
	var unlocked_cnt := 0
	for k in achievements.keys():
		if bool(achievements[k]["unlocked"]): unlocked_cnt += 1

	lines.append("=== CAMPAIGN & FREE ROAM OVERVIEW ===")
	lines.append("Bloodline: %s | Standing: %s | Neutral Banner: %s" % [race_name, get_favorability_label(race_name), "RAISED" if neutral_banner_active else "OFF"])
	lines.append("Act I (Pre-Tinkertown): %d / 40 Main Quests | Act II (Tinkertown): %d / 40 Main Quests" % [a1, a2])
	lines.append("Tinkertown Story Gate: %s (Free Roam is ALWAYS open across all 6 biomes!)" % ("UNLOCKED (40/40 Act I Complete!)" if a1 >= 40 else "Complete 40 Act I Quests to unlock Act II Story"))
	lines.append("Optional Side Quests: %d / 20 (Not required for story progression) | Achievements: %d / %d" % [sq_done, unlocked_cnt, achievements.size()])
	var cur := get_current_quest("act1_" if a1 < 40 else "act2_")
	if not cur.is_empty():
		var cqid := String(cur["id"])
		var trig: Array = QUEST_TRIGGERS.get(cqid, ["", 1])
		lines.append(">> CURRENT QUEST: %s — %s (%d/%d)" % [cur["title"], get_objective_text(cqid), mini(_quest_progress(cqid), int(trig[1])), int(trig[1])])
	lines.append("")
	lines.append("=== ACT I: THE SHATTERED DECK — 40 MAIN QUESTS (Each grants an Achievement) ===")
	for m in main_missions:
		if String(m["id"]).begins_with("act1_"):
			lines.append("[%s] %s — %s" % ["DONE" if m["done"] else "OPEN", m["id"], m["title"]])
	lines.append("")
	lines.append("=== ACT II: THE GEARS OF TINKERTOWN — 40 MAIN QUESTS (Each grants an Achievement) ===")
	for m in main_missions:
		if String(m["id"]).begins_with("act2_"):
			lines.append("[%s] %s — %s" % ["DONE" if m["done"] else "OPEN", m["id"], m["title"]])
	lines.append("")
	lines.append("=== 20 OPTIONAL SIDE QUESTS (Not required for story · Each grants an Achievement) ===")
	for sq in side_quests:
		lines.append("[%d/%d] %s — %s: %s" % [sq["progress"], sq["target"], sq["id"], sq["title"], sq["desc"]])
	return "\n".join(lines)
