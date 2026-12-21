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
signal character_fallen(char_id: String, volume: int, cause: String, keepsake: String)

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

var main_missions: Array[Dictionary] = [] # 80 Main Quests (40 Act I + 40 Act II across Volumes I-VI)
var side_quests: Array[Dictionary] = []   # 20 Optional Side Quests (not required for progression)
var achievements: Dictionary = {}         # 140 Total Achievements (100 Quest + 40 Minecraft-style)
var quest_stats: Dictionary = {}          # stat_key -> int (kills, talk:npc_x, visit:Biome, forge, ...)
var quest_baselines: Dictionary = {}      # quest_id -> stat value snapshot when the quest became active
var fallen_characters: Dictionary = {}    # char_id -> memorial entry Dictionary (Vol. II-VI consequences)
var _gate_notice_shown: bool = false
var tracked_quest_id: String = ""
var _advancing_story: bool = false
const CANONICAL_SIX_BIOMES: Array[String] = ["Emerald Whisperwoods", "Sunscorch Desert", "Frostpeak Tundra", "Obsidian Ashlands", "Harbor of Dawn", "Tinkertown Clockwork District"]
var skill_tree: SkillTreeSystem = null
var lore_chronicle: LoreChronicleSystem = null

const VOLUME_TITLES := {
	1: "First Bell at Dawnspire",
	2: "Thorns Beneath the Cloister",
	3: "Ash on the Red Meridian",
	4: "The Faceless Gears of Ironspire",
	5: "Blood on the Abyssal Charts",
	6: "The Day the Seal Cracked",
}

const VOLUME_ROMANS := {1: "I", 2: "II", 3: "III", 4: "IV", 5: "V", 6: "VI"}

# Key main quests that directly seed Volumes VII (7), VIII (8), and XI (11)
const QUEST_FORESHADOW_TARGETS := {
	"act1_01": 11, # Unwritten Card & the 27th Seat (The Pale Sovereign)
	"act1_05": 8,  # Archivist's Ledger — Soren Noctis's Year 1351 call-slip
	"act1_07": 11, # Forgemaster Kaelen — Lady Vespera Hollow's Ashlands slag contract
	"act1_09": 7,  # Alley Gargoyle wax seal — Lord Corvus Bellweather's Fourth-Epoch syndicate
	"act1_10": 11, # Oracle Sybil's Three Cards — The Pale Sovereign's second heartbeat
	"act1_15": 7,  # Ranger Sylva — Sister Maren Vane's 72-hour insomnia containment warrants
	"act1_20": 7,  # First Waygate Ignition & Kaelen Vance's fall — Bellweather's siphon
	"act1_25": 11, # Nomad Tariq — Lady Vespera Hollow's eleven-spoked ash crown convoys
	"act1_35": 8,  # Frostwarden Bjorn — Soren Noctis walking up a blizzard cliff
	"act1_39": 7,  # Brass Border Gate & Vex Marrow's duel — Fourth-Epoch gold parasite draught
	"act2_01": 7,  # Brass Rebellion — Lord Corvus Bellweather buying Tinkertown astrolabes
	"act2_04": 7,  # Clocksmith Tilda — forty winter masquerade mask-clasps
	"act2_05": 7,  # Inventor Vane — Sister Maren Vane's bedtime subpoena
	"act2_13": 7,  # Clockwork Bell & Prof. Halstead's fall — Bellweather's shipping manifest
	"act2_15": 8,  # Captain Thorne — Admiral Cassian Drell's ghost flagship The Ninth Meridian
	"act2_17": 11, # Quartermaster Rell — Eleventh Ledger Ashlands slag manifest
	"act2_19": 8,  # Navigator Isolde — Soren Noctis on the Harbor seawall
	"act2_25": 8,  # Exorcising the Oni & Elena Cross's stand — Drell's blockade coordinates
	"act2_34": 8,  # Depths of the Kraken — Fourth-Epoch chart signed by S. Noctis
	"act2_38": 11, # Sequence Ascension Ritual — subterranean pulse beneath the 27th Card
	"act2_39": 11, # The Day Has Come & Sera Lin's sacrifice — Eleventh Throne seal crack
	"act2_40": 8,  # Alpha Taros Rex finale — Silver Monocle curtain-raiser for Vol. VII/VIII/XI
}

const ACT1_LORE_HOOKS: Array[String] = [
	"Dawnlight Town's morning bell rings over Dawnspire Arcane Academy—touch the shrine and claim the Unwritten Card burning in your pocket.",
	"Register your Rank-F tag at the Taros Adventurers' Guildhall and arm yourself for Fifth-Epoch survival.",
	"Gaslamps flicker along Dawnspire Avenue past the Cathedral of the Sleepless Star—ignite your lantern before the fog thickens.",
	"Students and townsfolk trade hushed rumors around Dawnlight Square about Watchman Garrett's murder outside Blackthorn Watch-House.",
	"Archivist Maren unlocks Dawnspire's Grand Astral Library—where a stranger in a silver monocle signed out an unprinted Year 1351 almanac.",
	"Step beyond the Dawnlight Stone Gatehouse on your first Guildhall bounty and prove an Unawakened transfer can bleed beasts.",
	"Forgemaster Kaelen weighs iron tainted by Ashlands buyers working for Lady Vespera Hollow's distant 'Iron Coronation.'",
	"Open your Chronicle Ledger to track bloodline standing, Guild rank, and the First Tenet of the Acting Discipline.",
	"Hunt the Alley Gargoyle perched above Blackthorn Watch-House and pry a Fourth-Epoch crimson wax seal from its jaw.",
	"Inside The Crimson Divination Parlor, Oracle Sybil flips three blank cards and hears a second heartbeat beneath the 27th Seat.",
	"Carve your first Sequence node into the Skill Tree—acting the role cleanly so the potion remnant digests without fracturing your mind.",
	"Sweep the river ambush outside Dawnspire's east wall before the Autumn Term field exam marches into Emerald Whisperwoods.",
	"Cross Dawnlight Stone Gatehouse into Emerald Whisperwoods; the faculty-signed patrol route smells like a staged kill-box.",
	"Track Thorn Raptors sporting surgical brass resonance pins driven straight beneath their hide.",
	"Meet Ranger Sylva under the canopy—she warns that third-night insomniacs are being hauled off in Sister Maren Vane's velvet carriage.",
	"Follow the Glimmer Stag's silver spoor toward the hidden astral siphon humming beneath the Whisperwoods floor.",
	"Break a Canopy Stalker ambush before it flanks Kaelen 'Jae-Min' Vance and Sera Lin's third-year squad.",
	"Strip an Emerald Mantis carapace to decode the Dawnspire foundry stamp etched onto its brass resonance pin.",
	"Bring down the panicking Forest Wyrm stampeded out of its lair by the rogue faculty's underground siphon.",
	"Ignite the First Waygate as the pack closes in—Kaelen Vance shatters his Cloister sabre holding the breach so you escape. Carve his name in Dawnspire's Memorial Alcove.",
	"Train your knuckles raw under Master Kenji in the Dueling Cloister; grief without Armament Aura gets you buried next.",
	"Open your inner eye with Seer Kora—she gives one rule: if Observation Aura brushes a silver monocle, shut your sight instantly.",
	"Leave Dawnlight Town's autumn rain behind and march south toward Sunscorch Desert on the siphon courier's trail.",
	"Fight through the Red Mesa outriders guarding the road to the Red-Sand Solar Observatory.",
	"Council with Nomad Tariq—he tracked eleven-spoked ash-crown wagons hauling lead-lined crates for Lady Vespera Hollow.",
	"Crack a Dune Carapace patrolling the buried vaults beneath the Red-Sand Solar Observatory.",
	"Harvest Sunscale Scorpion venom used by smugglers to cut black-market Sequence draughts.",
	"Cut through a Sandstorm Scarab swarm converging on a shattered Fourth-Epoch star-chart beacon.",
	"Slay the Mirage Serpent coiling inside the Observatory's ruined colonnade.",
	"Take the Eye of the Solar Basilisk—its optic lens matches Tinkertown's precision astrolabe grind.",
	"Turn north into Frostpeak Tundra's whiteout gales toward the Frostpeak Bell-Monastery.",
	"Survive a Frost Direwolf pack stalking the frozen pilgrims' road.",
	"Fell a Glacial Mammoth carrying Dawnspire top-rank cipher tags tangled in its harness.",
	"Ground a Rime Drake circling the resonant stone spire of the Frostpeak Bell-Monastery.",
	"Speak with Frostwarden Bjorn—he swears a bare-headed man in a silver monocle asked what year the bells stopped ringing, then walked straight up an ice cliff.",
	"Extinguish a Cryo Wraith feeding on the monastery's frozen Third-Epoch bell echoes.",
	"Crack a Permafrost Beetle's shell to recover a syndicate courier tube addressed to Tinkertown.",
	"Drop a Holographic Ping across the southeast ridge to triangulate the rogue siphon relay.",
	"Confront Rival Vex Marrow at the Brass Border Gate—his veins black with Lord Corvus Bellweather's parasite draught. End the duel cleanly in the snow.",
	"Cross the Brass Border Gate into Tinkertown with Vex's dying warning ringing in your ears: the whole metropolis is a ritual circle."
]

const ACT2_LORE_HOOKS: Array[String] = [
	"Machinist Orin flags you down beneath the Cathedral of the Brass & Steam—someone paid unmarked Fourth-Epoch gold for every broken astrolabe in Tinkertown.",
	"Help Orin reinforce foundry steel as the Brass Rebellion's sabotage cells begin blowing pressure mains.",
	"Infiltrate Ironspire Metropolis under a fresh guise, walking past the Gilded Exchange's marble salons where nobles toast a staged crisis.",
	"Meet Clocksmith Tilda—Lord Corvus Bellweather just ordered forty zero-tension mask clasps for a winter 'Undying Masquerade.'",
	"Check Inventor Vane's Astral Coil inside the Ironspire Clockwork Foundry; his cousin Sister Maren Vane just sent him a polite sleep-audit subpoena.",
	"Purge rogue Clockwork Stalkers prowling the foundry catwalks on stolen Dawnspire patrol ciphers.",
	"Smash a Steam Sentinel guarding the sub-street conduit feeding the Cathedral of the Brass & Steam.",
	"Commandeer a Victorian Steam-Car to outrun a high-pressure valve meltdown through Ironspire's smog avenues.",
	"Forge a Rare-tier blade at the foundry anvil—standard steel snaps against Fourth-Epoch alloy.",
	"Clear the syndicate hit-squads hunting the missing Grand Gear-Spire mainspring.",
	"Land a surgical Critical Parry to halt the conduit saboteurs mid-strike.",
	"Clear the Alley Gargoyle snipers watching the Gilded Exchange's back alleys.",
	"Evolve Armament Aura as bell-tower assassins strike—Professor Rowan Halstead intercepts the killing blow, his pocket-chronometer stopping at 00:00 with Bellweather's manifest pinned inside.",
	"Break out of Ironspire down the coastal rail toward Harbor of Dawn before the Glass Regent's clerks seal the roads.",
	"Meet Captain Thorne at the Admiralty Guildhall—lookouts just sighted Admiral Cassian Drell's ghost flagship The Ninth Meridian sailing dead into a hurricane.",
	"Clear Tide Snappers swarming beneath the anchor-crested arches of the Cathedral of the Tempest Tide.",
	"Inspect Quartermaster Rell's dock-four ledger: twelve hundred crates of Ashlands slag bonded to Lady Vespera Hollow's Eleventh Ledger.",
	"Take the helm of a Harbor galleon and run the lighthouse channel through green storm-fog.",
	"Consult Navigator Isolde at the Salt-Barrel Tavern—Soren Noctis watched Drell's storm-front from the seawall and warned that the eighth meridian isn't rung yet.",
	"Master Perfect Dodges against masked syndicate assassins slipping off the Tinkertown supply barges.",
	"Hunt down Oni Hanpon stalking the breakwater under stolen Fourth-Epoch naval banners.",
	"Recover three cursed creature relics used to anchor the Oni blockade's storm-ward.",
	"Shatter an armored Oni Tennen Suit boarding the Harbor pier.",
	"Win a sanctioned brass-courtyard duel to claim command priority over the Harbor flotilla.",
	"Break the Oni encirclement with Torpor tactics—Quartermaster Elena Cross steers her powder-cutter into the basalt narrows so your fleet punches through.",
	"Land on the smoking beaches of Obsidian Ashlands where the sky glows copper at noon.",
	"Ignite three Astral Waygates along Basalt Ridge to keep a retreat line open to Dawnlight Town.",
	"Burn through a Cinder Moth swarm pouring out of the volcanic vents.",
	"Bring down an Ash Wyvern circling the approaches to the Sunken Astral Citadel.",
	"Crack a Magma Golem forged from the same Obsidian ore Lady Vespera Hollow has been hoarding for five winters.",
	"Cut through the Obsidian Oni Vanguard guarding the causeway to Odyssey Sanctuary.",
	"Slay the Abyssal Sea Serpent coiling around the drowned pillars of the Fourth-Epoch breakwater.",
	"Survive the Reef Leviathan's surge as the ocean boils around the Sanctuary's stepped outer arch.",
	"Descend on the Abyssal Kraken clutching a brass logbook annotated in the margin: 'S. Noctis, Vol. VIII.'",
	"Unlock six Sequence Skill Tree nodes—your Acting anchor must hold when the Chamber of the Twenty-Seven Seats opens.",
	"Temper four blades across your campaign to carry iron worthy of a First-Epoch threshold.",
	"Reach Level 10 and harden your body against the crushing astral pressure beneath Odyssey Sanctuary.",
	"Brew a high-sequence Ascension Potion at the Ritual Cauldron—even as the liquid boils crimson to a subterranean second heartbeat.",
	"Unlock a Keystone node inside the Chamber of the Twenty-Seven Seats—the First Seal cracks, and Sera Lin steps into the geometric rift to lock it with her own spirit.",
	"Shatter the Alpha Taros Rex on the cracked marble floor—ending Volume VI as a smiling voice in a silver monocle welcomes you toward Volumes VII, VIII, and XI."
]

func _ensure_lore_chronicle() -> LoreChronicleSystem:
	if lore_chronicle == null or not is_instance_valid(lore_chronicle):
		lore_chronicle = LoreChronicleSystem.new()
		lore_chronicle.name = "LoreChronicleSystem"
		add_child(lore_chronicle)
	return lore_chronicle

func _ready() -> void:
	_ensure_lore_chronicle()
	_build_campaign_quests_and_achievements()
	roll_world_race_favorability()

func _volume_for_qid(qid: String) -> int:
	if qid.begins_with("act1_"):
		var n := int(qid.substr(5))
		if n <= 12: return 1
		if n <= 24: return 2
		return 3
	if qid.begins_with("act2_"):
		var n := int(qid.substr(5))
		if n <= 14: return 4
		if n <= 28: return 5
		return 6
	return 1

func _build_campaign_quests_and_achievements() -> void:
	main_missions.clear()
	side_quests.clear()
	achievements.clear()

	# === ACT I: VOLUMES I-III (40 MAIN QUESTS: DAWNSPIRE ACADEMY -> WHISPERWOODS -> DESERT/TUNDRA) ===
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
		var vol := _volume_for_qid(qid)
		var vtitle := String(VOLUME_TITLES.get(vol, "First Bell at Dawnspire"))
		var vroman := String(VOLUME_ROMANS.get(vol, "I"))
		var hook := ACT1_LORE_HOOKS[i] if i < ACT1_LORE_HOOKS.size() else qtitle
		var fvol := int(QUEST_FORESHADOW_TARGETS.get(qid, 0))
		main_missions.append({
			"id": qid,
			"act": "Act I · Vol. %s: %s (%d/40)" % [vroman, vtitle, i + 1],
			"volume": vol,
			"volume_title": vtitle,
			"lore_hook": hook,
			"foreshadows_volume": fvol,
			"title": qtitle,
			"desc": "Vol. %s (%s) — %s Objective: %s (Free Roam always open)." % [vroman, vtitle, hook, get_objective_text(qid)],
			"done": false, "xp": 50 + i * 4, "gold": 35 + i * 3
		})
		achievements["ach_" + qid] = {
			"title": "Act I #%02d: %s" % [i + 1, qtitle],
			"desc": "Completed Vol. %s Main Quest #%d (%s)." % [vroman, i + 1, qtitle],
			"unlocked": false
		}

	# === ACT II: VOLUMES IV-VI (40 MAIN QUESTS: TINKERTOWN/IRONSPIRE -> HARBOR -> ASHLANDS & ODYSSEY) ===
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
		var vol := _volume_for_qid(qid)
		var vtitle := String(VOLUME_TITLES.get(vol, "The Faceless Gears of Ironspire"))
		var vroman := String(VOLUME_ROMANS.get(vol, "IV"))
		var hook := ACT2_LORE_HOOKS[i] if i < ACT2_LORE_HOOKS.size() else qtitle
		var fvol := int(QUEST_FORESHADOW_TARGETS.get(qid, 0))
		main_missions.append({
			"id": qid,
			"act": "Act II · Vol. %s: %s (%d/40)" % [vroman, vtitle, i + 1],
			"volume": vol,
			"volume_title": vtitle,
			"lore_hook": hook,
			"foreshadows_volume": fvol,
			"title": qtitle,
			"desc": "Vol. %s (%s) — %s Objective: %s." % [vroman, vtitle, hook, get_objective_text(qid)],
			"done": false, "xp": 90 + i * 5, "gold": 60 + i * 4
		})
		achievements["ach_" + qid] = {
			"title": "Act II #%02d: %s" % [i + 1, qtitle],
			"desc": "Completed Vol. %s Main Quest #%d (%s)." % [vroman, i + 1, qtitle],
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
		"taking_inventory":  {"title": "Taking Inventory",          "desc": "Open your Inventory, Stats, or Creative Menu [E / C / I]."},
		"armed_and_ready":   {"title": "Armed & Ready",             "desc": "Acquire and carry a Weapon in Slot [2]."},
		"hooked_in":         {"title": "Hooked In!",                "desc": "Acquire and carry a Grappling Hook in Slot [3]."},
		"torchbearer":       {"title": "Let There Be Light",        "desc": "Carry and ignite your Handheld Torch [B]."},
		"cartographer_ping": {"title": "Mark the Spot",             "desc": "Place a 3D Holographic Ping [P]."},
		"new_perspective":   {"title": "A New Perspective",         "desc": "Switch Minecraft Camera Perspectives [F5]."},
		"tinkerer_settings": {"title": "Fine-Tuned",                "desc": "Open the Pause & Settings Menu [Esc / O]."},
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
		"waygate_lord":      {"title": "Waygate Lord",              "desc": "Ignite 3 or more Astral Waygates."},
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
		if neutral_banner_active:
			complete_side_mission("sm_banner", progression)
			unlock_achievement("neutral_envoy")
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
	set_stat_max("talks", talked_npcs.size(), progression)
	notify("talk:" + npc_id, 1, progression)

func record_biome_visit(biome_name: String, progression: ProgressionSystem) -> void:
	var canonical := "Harbor of Dawn" if biome_name == "Azure Coast & Sea" else biome_name
	if not visited_biomes.has(canonical):
		visited_biomes[canonical] = true
	var canon_count := 0
	for cb: String in CANONICAL_SIX_BIOMES:
		if visited_biomes.has(cb):
			canon_count += 1
	if canon_count >= 6:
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
	if key == "talks":
		return maxi(talked_npcs.size(), get_stat(key))
	var val := get_stat(key)
	if key.begins_with("talk:"):
		if quest_baselines.has(qid):
			val -= int(quest_baselines[qid])
	return maxi(0, val)

func _advance_story(progression: ProgressionSystem) -> void:
	if _advancing_story:
		return
	_advancing_story = true
	# Loop so several already-satisfied quests chain-complete in order without re-entrancy.
	for _guard in range(90):
		var act_prefix := "act1_" if not is_tinkertown_story_unlocked() else "act2_"
		var cur := get_current_quest(act_prefix)
		if cur.is_empty():
			break
		var qid := String(cur["id"])
		var trig: Array = QUEST_TRIGGERS.get(qid, [])
		if trig.is_empty() or _quest_progress(qid) < int(trig[1]):
			break
		complete_main_mission(qid, progression)
	_advancing_story = false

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
		"torch": return "Ignite your Torch [B]"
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

# === 27-VOLUME SAGA & DAWNSPIRE MEMORIAL HELPERS ===
func get_current_volume() -> int:
	var prefix := "act1_" if not is_tinkertown_story_unlocked() else "act2_"
	var cur := get_current_quest(prefix)
	if cur.is_empty():
		return 6
	return int(cur.get("volume", _volume_for_qid(String(cur.get("id", "act1_01")))))

func get_volume_progress(vol: int) -> Dictionary:
	var clamped_vol := clampi(vol, 1, 6)
	var total := 0
	var completed := 0
	for m in main_missions:
		if int(m.get("volume", 1)) == clamped_vol:
			total += 1
			if bool(m.get("done", false)):
				completed += 1
	return {
		"volume": clamped_vol,
		"roman": String(VOLUME_ROMANS.get(clamped_vol, "I")),
		"title": String(VOLUME_TITLES.get(clamped_vol, "")),
		"completed": completed,
		"total": total,
		"done": total > 0 and completed >= total,
	}

func record_character_death(char_id: String, volume: int, cause: String, keepsake: String = "") -> Dictionary:
	var lc := _ensure_lore_chronicle()
	var entry := lc.record_character_death(char_id, volume, cause, keepsake)
	if not entry.is_empty():
		var canonical := String(entry.get("char_id", char_id))
		var is_new := not fallen_characters.has(canonical)
		fallen_characters[canonical] = entry
		if is_new:
			character_fallen.emit(canonical, int(entry.get("volume", volume)), String(entry.get("cause", cause)), String(entry.get("keepsake", keepsake)))
			story_notice.emit("MEMORIAL INSCRIBED (Vol. %s): %s has fallen. Keepsake acquired: %s." % [
				String(VOLUME_ROMANS.get(int(entry.get("volume", volume)), str(volume))),
				String(entry.get("name", canonical)),
				String(entry.get("keepsake", keepsake))
			])
	return entry

func is_character_fallen(char_id: String) -> bool:
	var lc := _ensure_lore_chronicle()
	var canonical := lc.resolve_character_id(char_id)
	return fallen_characters.has(canonical) or lc.is_character_fallen(canonical)

func get_memorial_entries() -> Array[Dictionary]:
	var lc := _ensure_lore_chronicle()
	for k in fallen_characters.keys():
		if not lc.fallen_characters.has(k):
			lc.fallen_characters[k] = (fallen_characters[k] as Dictionary).duplicate(true)
	return lc.get_memorial_entries()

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
	var lc_save := _ensure_lore_chronicle().to_save_dict()
	var merged_fallen := (lc_save.get("fallen_characters", {}) as Dictionary).duplicate(true)
	for fk in fallen_characters.keys():
		merged_fallen[fk] = (fallen_characters[fk] as Dictionary).duplicate(true)
	return {
		"main_done": main_done, "side": side_prog, "achievements": ach_unlocked,
		"stats": quest_stats.duplicate(), "baselines": quest_baselines.duplicate(),
		"favorability": race_favorability.duplicate(), "banner_owned": neutral_banner_owned,
		"banner_active": neutral_banner_active, "talked": talked_npcs.duplicate(),
		"visited": visited_biomes.duplicate(), "cutscenes": seen_cutscenes.duplicate(),
		"fallen_characters": merged_fallen,
		"discovered_clues": (lc_save.get("discovered_clues", {}) as Dictionary).duplicate(true),
		"tracked_quest_id": tracked_quest_id,
	}

func _safe_dict(v: Variant) -> Dictionary:
	return (v as Dictionary).duplicate() if v is Dictionary else {}

func from_save_dict(d: Dictionary) -> void:
	# Restores state silently (no XP/gold re-grant, no achievement popups).
	var main_raw: Variant = d.get("main_done", [])
	var main_done: Array = main_raw as Array if main_raw is Array else []
	for m in main_missions:
		m["done"] = main_done.has(String(m["id"]))
	var side_prog: Dictionary = _safe_dict(d.get("side", {}))
	for q in side_quests:
		var sqid := String(q["id"])
		q["progress"] = 1 if sqid in ["sq_16", "sq_17"] else 0
		q["done"] = false
		var sp_raw: Variant = side_prog.get(sqid, [])
		if sp_raw is Array and (sp_raw as Array).size() == 2:
			var sp := sp_raw as Array
			q["progress"] = int(sp[0])
			q["done"] = bool(sp[1])
	var ach_raw: Variant = d.get("achievements", [])
	var ach_unlocked: Array = ach_raw as Array if ach_raw is Array else []
	for k in achievements.keys():
		achievements[k]["unlocked"] = ach_unlocked.has(String(k))
	# Reconcile per-quest achievements for completed quests
	for m in main_missions:
		if bool(m["done"]) and achievements.has("ach_" + String(m["id"])):
			achievements["ach_" + String(m["id"])]["unlocked"] = true
	for q in side_quests:
		if bool(q["done"]) and achievements.has("ach_" + String(q["id"])):
			achievements["ach_" + String(q["id"])]["unlocked"] = true
	tracked_quest_id = String(d.get("tracked_quest_id", ""))
	quest_stats = _safe_dict(d.get("stats", {}))
	quest_baselines = _safe_dict(d.get("baselines", {}))
	if d.has("favorability") and d["favorability"] is Dictionary:
		race_favorability = _safe_dict(d["favorability"])
	neutral_banner_owned = bool(d.get("banner_owned", false))
	neutral_banner_active = bool(d.get("banner_active", false))
	talked_npcs = _safe_dict(d.get("talked", {}))
	visited_biomes = _safe_dict(d.get("visited", {}))
	seen_cutscenes = _safe_dict(d.get("cutscenes", {}))
	fallen_characters = _safe_dict(d.get("fallen_characters", {}))
	var lc := _ensure_lore_chronicle()
	lc.from_save_dict({
		"fallen_characters": fallen_characters,
		"discovered_clues": _safe_dict(d.get("discovered_clues", {})),
	})
	_prime_current_baselines()
	favorability_changed.emit()

func unlock_achievement(ach_id: String) -> bool:
	if not achievements.has(ach_id):
		return false
	var a: Dictionary = achievements[ach_id]
	if bool(a["unlocked"]):
		return false
	a["unlocked"] = true
	achievement_unlocked.emit(String(a["title"]), String(a["desc"]))
	return true

func complete_main_mission(mid: String, progression: ProgressionSystem) -> bool:
	var resolved := String(MISSION_ALIASES.get(mid, mid))
	for m in main_missions:
		if String(m["id"]) == resolved and not bool(m["done"]):
			m["done"] = true
			# Unlock achievement BEFORE add_xp / mission_completed so autosaves capture both atomically.
			unlock_achievement("ach_" + resolved)
			var gold_gain := int(m["gold"])
			if skill_tree:
				gold_gain = int(round(float(gold_gain) * skill_tree.get_quest_duel_gold_mult()))
			if progression:
				progression.gold_pounds += gold_gain
				progression.add_xp(int(m["xp"]))
				progression.stats_changed.emit()
			_prime_current_baselines()
			mission_completed.emit("MAIN QUEST", String(m["title"]), "+%d XP, +%dg" % [m["xp"], gold_gain])
			var fallen_entry := _ensure_lore_chronicle().check_quest_character_fall(resolved)
			if not fallen_entry.is_empty():
				var fcid := String(fallen_entry.get("char_id", ""))
				if not fallen_characters.has(fcid):
					fallen_characters[fcid] = fallen_entry
					character_fallen.emit(fcid, int(fallen_entry.get("volume", 1)), String(fallen_entry.get("cause", "")), String(fallen_entry.get("keepsake", "")))
					story_notice.emit("MEMORIAL INSCRIBED: %s fell in Vol. %s. Keepsake: %s." % [
						String(fallen_entry.get("name", fcid)),
						String(VOLUME_ROMANS.get(int(fallen_entry.get("volume", 1)), "I")),
						String(fallen_entry.get("keepsake", ""))
					])
			if resolved == "act1_40" and is_tinkertown_story_unlocked():
				story_notice.emit("ACT I COMPLETE (Vol. I-III)! Vol. IV — The Faceless Gears of Ironspire has begun.")
			if tracked_quest_id == resolved:
				tracked_quest_id = ""
			var nxt := get_current_quest("act1_" if not is_tinkertown_story_unlocked() else "act2_")
			if not nxt.is_empty():
				story_notice.emit("NEXT QUEST [Vol. %s]: %s — %s" % [String(VOLUME_ROMANS.get(int(nxt.get("volume", 1)), "I")), nxt["title"], get_objective_text(String(nxt["id"]))])
			if not _advancing_story:
				_advance_story(progression)
			return true
	return false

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

func complete_side_mission(smid: String, progression: ProgressionSystem) -> bool:
	var resolved := String(MISSION_ALIASES.get(smid, smid))
	return advance_side_quest(resolved, 999, progression)

func advance_side_quest(sqid: String, amount: int, progression: ProgressionSystem) -> bool:
	var resolved := String(MISSION_ALIASES.get(sqid, sqid))
	for q in side_quests:
		if String(q["id"]) == resolved and not bool(q["done"]):
			q["progress"] = mini(int(q["target"]), int(q["progress"]) + amount)
			if int(q["progress"]) >= int(q["target"]):
				q["done"] = true
				unlock_achievement("ach_" + resolved)
				var gold_gain := int(q["gold"])
				if skill_tree:
					gold_gain = int(round(float(gold_gain) * skill_tree.get_quest_duel_gold_mult()))
				if progression:
					progression.gold_pounds += gold_gain
					progression.add_xp(int(q["xp"]))
					progression.stats_changed.emit()
				if tracked_quest_id == resolved:
					tracked_quest_id = ""
				mission_completed.emit("SIDE QUEST", String(q["title"]), "+%d XP, +%dg" % [q["xp"], gold_gain])
				return true
	return false

func reset_for_new_game() -> void:
	quest_stats.clear()
	quest_baselines.clear()
	talked_npcs.clear()
	visited_biomes.clear()
	seen_cutscenes.clear()
	fallen_characters.clear()
	neutral_banner_owned = false
	neutral_banner_active = false
	_gate_notice_shown = false
	tracked_quest_id = ""
	for m in main_missions:
		m["done"] = false
	for q in side_quests:
		var sqid := String(q["id"])
		q["progress"] = 1 if sqid in ["sq_16", "sq_17"] else 0
		q["done"] = false
	for k in achievements.keys():
		achievements[k]["unlocked"] = false
	if lore_chronicle != null and is_instance_valid(lore_chronicle):
		lore_chronicle.discovered_clues.clear()
		lore_chronicle.fallen_characters.clear()
	roll_world_race_favorability()

func set_tracked_quest(qid: String) -> bool:
	var resolved := String(MISSION_ALIASES.get(qid, qid))
	for m in main_missions:
		if String(m["id"]) == resolved:
			tracked_quest_id = resolved
			return true
	for q in side_quests:
		if String(q["id"]) == resolved:
			tracked_quest_id = resolved
			return true
	return false

func _get_waypoint_for_objective(key: String) -> Dictionary:
	if key.begins_with("visit:"):
		var bn := key.substr(6)
		match bn:
			"Tinkertown Clockwork District": return {"pos": Vector3(68, 0, 54), "region": bn}
			"Emerald Whisperwoods": return {"pos": Vector3(-72, 0, -56), "region": bn}
			"Sunscorch Desert": return {"pos": Vector3(88, 0, -76), "region": bn}
			"Frostpeak Tundra": return {"pos": Vector3(-86, 0, 68), "region": bn}
			"Obsidian Ashlands": return {"pos": Vector3(12, 0, -112), "region": bn}
			"Harbor of Dawn", "Azure Coast & Sea": return {"pos": Vector3(132, 0, 8), "region": "Harbor of Dawn"}
	if key == "forge" or key == "forge_rare": return {"pos": Vector3(-8, 0, -6), "region": "Dawnlight Hub Plaza"}
	if key == "brew": return {"pos": Vector3(8, 0, -6), "region": "Dawnlight Hub Plaza"}
	if key == "weapon": return {"pos": Vector3(11, 0, 6), "region": "Dawnlight Hub Plaza"}
	if key == "ship": return {"pos": Vector3(143, 0, 3), "region": "Harbor of Dawn"}
	if key == "steam_car": return {"pos": Vector3(-19, 0, 11), "region": "Dawnlight Hub Plaza"}
	return {"pos": Vector3.ZERO, "region": "Dawnlight Hub Plaza"}

func get_tracked_quest_summary() -> Dictionary:
	if not tracked_quest_id.is_empty():
		for m in main_missions:
			if String(m["id"]) == tracked_quest_id and not bool(m["done"]):
				var t_arr: Array = QUEST_TRIGGERS.get(tracked_quest_id, ["", 1])
				var wp := _get_waypoint_for_objective(String(t_arr[0]))
				return {
					"id": tracked_quest_id, "title": String(m["title"]),
					"subtitle": get_objective_text(tracked_quest_id),
					"progress": mini(_quest_progress(tracked_quest_id), maxi(1, int(t_arr[1]))),
					"target": maxi(1, int(t_arr[1])), "kind": "main",
					"waypoint_pos": wp["pos"], "region": String(wp["region"])
				}
		for q in side_quests:
			if String(q["id"]) == tracked_quest_id and not bool(q["done"]):
				return {
					"id": tracked_quest_id, "title": String(q["title"]),
					"subtitle": String(q.get("desc", "")),
					"progress": int(q["progress"]), "target": int(q["target"]),
					"kind": "side", "waypoint_pos": Vector3.ZERO, "region": "Optional"
				}
	var a1 := get_act1_completed_count()
	var cur := get_current_quest("act1_" if a1 < 40 else "act2_")
	if not cur.is_empty():
		var cqid := String(cur["id"])
		var t_arr2: Array = QUEST_TRIGGERS.get(cqid, ["", 1])
		var wp2 := _get_waypoint_for_objective(String(t_arr2[0]))
		return {
			"id": cqid, "title": String(cur["title"]),
			"subtitle": get_objective_text(cqid),
			"progress": mini(_quest_progress(cqid), maxi(1, int(t_arr2[1]))),
			"target": maxi(1, int(t_arr2[1])), "kind": "main",
			"waypoint_pos": wp2["pos"], "region": String(wp2["region"])
		}
	return {"id": "", "title": "All Main Quests Complete", "subtitle": "Free roam & hunt optional quests / bounties.", "progress": 80, "target": 80, "kind": "complete", "waypoint_pos": Vector3.ZERO, "region": ""}

func get_achievement_progress(ach_id: String) -> Dictionary:
	if not achievements.has(ach_id):
		return {"current": 0, "target": 1}
	if bool(achievements[ach_id].get("unlocked", false)):
		return {"current": 1, "target": 1}
	if ach_id.begins_with("ach_"):
		var qid := ach_id.substr(4)
		if QUEST_TRIGGERS.has(qid):
			var t_arr: Array = QUEST_TRIGGERS[qid]
			return {"current": mini(_quest_progress(qid), maxi(1, int(t_arr[1]))), "target": maxi(1, int(t_arr[1]))}
		for q in side_quests:
			if String(q["id"]) == qid:
				return {"current": int(q["progress"]), "target": maxi(1, int(q["target"]))}
	match ach_id:
		"monster_hunter": return {"current": mini(get_stat("kills"), 10), "target": 10}
		"social_butterfly": return {"current": mini(talked_npcs.size(), 5), "target": 5}
		"globe_trotter":
			var c := 0
			for cb: String in CANONICAL_SIX_BIOMES:
				if visited_biomes.has(cb): c += 1
			return {"current": c, "target": 6}
		"waygate_lord": return {"current": mini(get_stat("waygates"), 3), "target": 3}
		"duel_champion": return {"current": mini(get_stat("duel"), 3), "target": 3}
		"level_5": return {"current": mini(get_stat("level"), 5), "target": 5}
		"level_10": return {"current": mini(get_stat("level"), 10), "target": 10}
	return {"current": 0, "target": 1}

func get_active_quest_hud_line() -> String:
	var a1 := get_act1_completed_count()
	var a2 := get_act2_completed_count()
	var prefix := "act1_" if a1 < 40 else "act2_"
	var cur := get_current_quest(prefix)
	if cur.is_empty():
		return "Volumes I-VI Complete (Act I %d/40 · Act II %d/40)" % [a1, a2]
	var cqid := String(cur["id"])
	var trig: Array = QUEST_TRIGGERS.get(cqid, ["", 1])
	var target := maxi(1, int(trig[1]))
	return "Quest: %s (%d/%d) — %s" % [String(cur["title"]), mini(_quest_progress(cqid), target), target, get_objective_text(cqid)]

func get_journal_summary(race_name: String) -> String:
	var lines: Array[String] = []
	var a1 := get_act1_completed_count()
	var a2 := get_act2_completed_count()
	var cur_vol := get_current_volume()
	var sq_done := 0
	for q in side_quests:
		if bool(q["done"]): sq_done += 1
	var unlocked_cnt := 0
	for k in achievements.keys():
		if bool(achievements[k]["unlocked"]): unlocked_cnt += 1
	var memorials := get_memorial_entries()

	lines.append("=== LEGENDS OF THE TAROS — 27-VOLUME SAGA (PLAYABLE VOLUMES I-VI) ===")
	lines.append("Current Volume: Vol. %s — %s | Bloodline: %s | Standing: %s | Neutral Banner: %s" % [
		String(VOLUME_ROMANS.get(cur_vol, "I")), String(VOLUME_TITLES.get(cur_vol, "")),
		race_name, get_favorability_label(race_name), "RAISED" if neutral_banner_active else "OFF"
	])
	lines.append("Act I (Vol. I-III): %d / 40 Main Quests | Act II (Vol. IV-VI): %d / 40 Main Quests" % [a1, a2])
	lines.append("Tinkertown Story Gate: %s (Free Roam is ALWAYS open across all 6 biomes!)" % ("UNLOCKED (40/40 Act I Complete!)" if a1 >= 40 else "Complete 40 Act I Quests to unlock Act II Story"))
	lines.append("Optional Side Quests: %d / 20 | Achievements: %d / %d | Dawnspire Memorial Alcove: %d Fallen" % [sq_done, unlocked_cnt, achievements.size(), memorials.size()])
	var cur := get_current_quest("act1_" if a1 < 40 else "act2_")
	if not cur.is_empty():
		var cqid := String(cur["id"])
		var trig: Array = QUEST_TRIGGERS.get(cqid, ["", 1])
		lines.append(">> CURRENT QUEST [Vol. %s]: %s — %s (%d/%d)" % [String(VOLUME_ROMANS.get(int(cur.get("volume", 1)), "I")), cur["title"], get_objective_text(cqid), mini(_quest_progress(cqid), int(trig[1])), int(trig[1])])
	if not memorials.is_empty():
		lines.append("")
		lines.append("=== DAWNSPIRE MEMORIAL ALCOVE (FALLEN CLASSMATES & MENTORS) ===")
		for mem in memorials:
			lines.append("* [Vol. %s] %s — Keepsake: %s" % [String(VOLUME_ROMANS.get(int(mem.get("volume", 1)), "I")), String(mem.get("name", "")), String(mem.get("keepsake", ""))])
	lines.append("")
	lines.append("=== ACT I: VOLUMES I-III — 40 MAIN QUESTS (Each grants an Achievement) ===")
	for m in main_missions:
		if String(m["id"]).begins_with("act1_"):
			lines.append("[%s] [V%d] %s — %s" % ["DONE" if m["done"] else "OPEN", int(m.get("volume", 1)), m["id"], m["title"]])
	lines.append("")
	lines.append("=== ACT II: VOLUMES IV-VI — 40 MAIN QUESTS (Each grants an Achievement) ===")
	for m in main_missions:
		if String(m["id"]).begins_with("act2_"):
			lines.append("[%s] [V%d] %s — %s" % ["DONE" if m["done"] else "OPEN", int(m.get("volume", 4)), m["id"], m["title"]])
	lines.append("")
	lines.append("=== 20 OPTIONAL SIDE QUESTS (Not required for story · Each grants an Achievement) ===")
	for sq in side_quests:
		lines.append("[%d/%d] %s — %s: %s" % [sq["progress"], sq["target"], sq["id"], sq["title"], sq["desc"]])
	return "\n".join(lines)
