class_name SkillTreeSystem
extends Node

## Deep 5-Branch / 45-Node Skill Tree System (Researched from Top 50 RPGs: Path of Exile,
## Cyberpunk 2077 2.0, Borderlands 3, Diablo IV, FFX, Skyrim, Baldur's Gate 3, Ghost of Tsushima):
## - 5 Pillars: Combat & Brawler, Grapple & Acrobatics, Waypoint & Astral Mobility, Arcane Pathway, Aura & Bloodline
## - True DAG branching (Root -> Tier 2 Fork -> Tier 3 Specialization -> Tier 4 Build-Defining Keystones)
## - All Special Attacks ([Z]/[X]/[Shift+C]), Grapple Arts, Waypoint/Blink Arts & Aura Mastery grow from this tree
## - Gaming-Consensus Respec: Leaf-Node Undo (15g / Free in Creative) + Full Respec (50g / Free in Creative)
##   with automatic anti-orphan prerequisite protection.

signal skill_tree_changed
signal skill_event(msg: String)

const BRANCH_ORDER: Array[String] = ["combat", "grapple", "waypoint", "arcane", "aura"]
const BRANCH_TITLES := {
	"combat":   "I. Vanguard & Brawler (Special Attacks & Combos)",
	"grapple":  "II. Grapple & Acrobatics (Hook Arts & Aerial)",
	"waypoint": "III. Waypoint & Astral Mobility (Blink & Anchors)",
	"arcane":   "IV. Arcane Pathway & Spell-Weaving",
	"aura":     "V. Aura (Haki), Bloodline & Survival"
}

# 45 Nodes (9 per branch: 1 Root -> 2 Tier-2 Forks -> 2 Tier-3 Sub-Branches -> 2 Tier-3 Synergies -> 2 Tier-4 Keystones)
const NODES := {
	# === BRANCH 1: VANGUARD & BRAWLER (9) ===
	"c_root":        {"branch": "combat", "tier": 1, "name": "Combat Stance",       "cost": 1, "requires": [],                "keystone": false, "desc": "Unlocks [Z] Special Attack mastery & +10% melee/gauntlet/claw damage."},
	"c_heavy":       {"branch": "combat", "tier": 2, "name": "Crushing Cleave",     "cost": 1, "requires": ["c_root"],        "keystone": false, "desc": "Left Fork: +25% 3rd-Hit Heavy Finisher damage & +20% Torpor buildup."},
	"c_brawler":     {"branch": "combat", "tier": 2, "name": "Claw & Fist Tempo",   "cost": 1, "requires": ["c_root"],        "keystone": false, "desc": "Right Fork: -18% attack cooldown with Gauntlets, Claws & Combat fists."},
	"c_breaker":     {"branch": "combat", "tier": 3, "name": "Shield Shatterer",    "cost": 1, "requires": ["c_heavy"],       "keystone": false, "desc": "Unlocks [X] Impact Surge & +45% Guard Break power vs Arcane Shields."},
	"c_slam":        {"branch": "combat", "tier": 3, "name": "Seismic Finisher",    "cost": 1, "requires": ["c_heavy"],       "keystone": false, "desc": "Unlocks [Shift+C] Ground Slam AoE (+35% radius & knockback)."},
	"c_parry":       {"branch": "combat", "tier": 3, "name": "Iron Reflexes",       "cost": 1, "requires": ["c_brawler"],     "keystone": false, "desc": "Widens Critical Parry [F] window & +35% reflected parry damage."},
	"c_dodge":       {"branch": "combat", "tier": 3, "name": "Phantom Footwork",    "cost": 1, "requires": ["c_brawler"],     "keystone": false, "desc": "Perfect Dodge [Q] grants +50% counter damage & restores +35 Stamina."},
	"c_key_titan":   {"branch": "combat", "tier": 4, "name": "KEYSTONE: Juggernaut","cost": 2, "requires": ["c_breaker", "c_slam"],  "keystone": true, "desc": "Every 3rd combo hit unleashes a shockwave (+40% DMG, massive Torpor)."},
	"c_key_duelist": {"branch": "combat", "tier": 4, "name": "KEYSTONE: Blademaster","cost": 2,"requires": ["c_parry", "c_dodge"],   "keystone": true, "desc": "Parries & Perfect Dodges reset [Z]/[X] cooldowns and boost crit +30%."},

	# === BRANCH 2: GRAPPLE & ACROBATICS (9) ===
	"g_root":        {"branch": "grapple", "tier": 1, "name": "Tether Mastery",     "cost": 1, "requires": [],                "keystone": false, "desc": "Unlocks [Z] Reel Pull special & +15% Grappling Hook range."},
	"g_zip":         {"branch": "grapple", "tier": 2, "name": "Kinetic Zip-Slam",   "cost": 1, "requires": ["g_root"],        "keystone": false, "desc": "Left Fork: Unlocks [X] Zip Slam (+30% pull speed & aerial slam DMG)."},
	"g_glide":       {"branch": "grapple", "tier": 2, "name": "Thermal Aim-Glide",  "cost": 1, "requires": ["g_root"],        "keystone": false, "desc": "Right Fork: Doubles Aim-Glide duration & +15% sprint/parkour speed."},
	"g_cyclone":     {"branch": "grapple", "tier": 3, "name": "Tether Cyclone",     "cost": 1, "requires": ["g_zip"],         "keystone": false, "desc": "Unlocks [Shift+C] Tether Cyclone AoE pulling foes inward for heavy burst."},
	"g_snare":       {"branch": "grapple", "tier": 3, "name": "Viper Hook-Break",   "cost": 1, "requires": ["g_zip"],         "keystone": false, "desc": "Hook skills deal +40% Arcane Shield shatter & +25% Torpor."},
	"g_reach":       {"branch": "grapple", "tier": 3, "name": "Skyline Long-Line",  "cost": 1, "requires": ["g_glide"],       "keystone": false, "desc": "+35% Grappling Hook max range & stronger Bullet Jump impulse."},
	"g_wall":        {"branch": "grapple", "tier": 3, "name": "Shadow Acrobat",     "cost": 1, "requires": ["g_glide"],       "keystone": false, "desc": "-30% Dodge Roll stamina cost & faster aerial recovery."},
	"g_key_reaper":  {"branch": "grapple", "tier": 4, "name": "KEYSTONE: Sky Reaper","cost": 2,"requires": ["g_cyclone", "g_snare"], "keystone": true, "desc": "Aerial & Grapple attacks deal +45% damage and guarantee Guard Break."},
	"g_key_wind":    {"branch": "grapple", "tier": 4, "name": "KEYSTONE: Gale King","cost": 2, "requires": ["g_reach", "g_wall"],    "keystone": true, "desc": "+25% global movement speed & near-infinite Aim-Glide momentum."},

	# === BRANCH 3: WAYPOINT & ASTRAL MOBILITY (9) ===
	"w_root":        {"branch": "waypoint", "tier": 1, "name": "Waygate Attunement","cost": 1, "requires": [],                "keystone": false, "desc": "+25% XP & Gold from discovering Waygates, Shrines, and Biomes."},
	"w_blink":       {"branch": "waypoint", "tier": 2, "name": "Astral Blink Art",  "cost": 1, "requires": ["w_root"],        "keystone": false, "desc": "Left Fork: Unlocks & enhances [G] Astral Blink (+35% blink range)."},
	"w_anchor":      {"branch": "waypoint", "tier": 2, "name": "Anchor Architect",  "cost": 1, "requires": ["w_root"],        "keystone": false, "desc": "Right Fork: Personal Anchors [U] cost 0 Spirituality & work faster."},
	"w_blink_cd":    {"branch": "waypoint", "tier": 3, "name": "Phase Stride",      "cost": 1, "requires": ["w_blink"],       "keystone": false, "desc": "-40% Astral Blink [G] cooldown & brief i-frames after blinking."},
	"w_blink_dmg":   {"branch": "waypoint", "tier": 3, "name": "Rift Ambush",       "cost": 1, "requires": ["w_blink"],       "keystone": false, "desc": "First attack after Astral Blink [G] deals +40% bonus damage."},
	"w_compass":     {"branch": "waypoint", "tier": 3, "name": "Compass Cartography","cost": 1,"requires": ["w_anchor"],      "keystone": false, "desc": "+20% Ship & Steam-Car speed and wider Waygate auto-discovery radius."},
	"w_recall":      {"branch": "waypoint", "tier": 3, "name": "Quick Recall",      "cost": 1, "requires": ["w_anchor"],      "keystone": false, "desc": "Waygate Fast Travel [M] restores 50% HP & Stamina on arrival."},
	"w_key_void":    {"branch": "waypoint", "tier": 4, "name": "KEYSTONE: Rift Lord","cost": 2,"requires": ["w_blink_cd", "w_blink_dmg"], "keystone": true, "desc": "Astral Blink leaves an explosive Spirit Nova & resets on enemy kill."},
	"w_key_omni":    {"branch": "waypoint", "tier": 4, "name": "KEYSTONE: Omnipresent","cost": 2,"requires": ["w_compass", "w_recall"],   "keystone": true, "desc": "Full HP/Spirit restore on any Waygate warp + 2x exploration rewards."},

	# === BRANCH 4: ARCANE PATHWAY & SPELL-WEAVING (9) ===
	"p_root":        {"branch": "arcane", "tier": 1, "name": "Spirit Conduit",      "cost": 1, "requires": [],                "keystone": false, "desc": "Unlocks [Z] Pathway Bolt mastery & +25 Max Spirituality."},
	"p_distort":     {"branch": "arcane", "tier": 2, "name": "Arcane Distortion",   "cost": 1, "requires": ["p_root"],        "keystone": false, "desc": "Left Fork: Unlocks [X] Pathway Distortion (+25% Arcane AoE damage)."},
	"p_weave":       {"branch": "arcane", "tier": 2, "name": "Spell-Weaver's Flow", "cost": 1, "requires": ["p_root"],        "keystone": false, "desc": "Right Fork: Boosts Melee -> Skill Spell-Weave bonus from +30% to +50%."},
	"p_domain":      {"branch": "arcane", "tier": 3, "name": "Domain Expansion",    "cost": 1, "requires": ["p_distort"],     "keystone": false, "desc": "Unlocks [Shift+C] Pathway Domain Burst (+35% radius & heavy knockback)."},
	"p_overload":    {"branch": "arcane", "tier": 3, "name": "Astral Overload",     "cost": 1, "requires": ["p_distort"],     "keystone": false, "desc": "-20% cooldown on all [Z]/[X]/[Shift+C] Pathway Skills."},
	"p_siphon":      {"branch": "arcane", "tier": 3, "name": "Spirit Siphon",       "cost": 1, "requires": ["p_weave"],       "keystone": false, "desc": "Melee hits restore +8 Spirituality & extend Spell-Weave window."},
	"p_alchemy":     {"branch": "arcane", "tier": 3, "name": "Ritual Savant",       "cost": 1, "requires": ["p_weave"],       "keystone": false, "desc": "Cauldron Potions grant +50% bonus Max Spirituality & instant heal."},
	"p_key_cataclysm":{"branch": "arcane","tier": 4, "name": "KEYSTONE: Cataclysm", "cost": 2, "requires": ["p_domain", "p_overload"], "keystone": true, "desc": "[Shift+C] Domain Burst deals +60% damage & ignites all foes in range."},
	"p_key_archon":  {"branch": "arcane", "tier": 4, "name": "KEYSTONE: Archon",    "cost": 2, "requires": ["p_siphon", "p_alchemy"],  "keystone": true, "desc": "Every Spell-Weave restores HP & grants +25% all damage for 5s."},

	# === BRANCH 5: AURA (HAKI), BLOODLINE & SURVIVAL (9) ===
	"a_root":        {"branch": "aura", "tier": 1, "name": "Awakened Will",         "cost": 1, "requires": [],                "keystone": false, "desc": "+50% faster Armament [H] & Observation [Shift+H] XP leveling."},
	"a_arm_power":   {"branch": "aura", "tier": 2, "name": "Obsidian Hardening",    "cost": 1, "requires": ["a_root"],        "keystone": false, "desc": "Left Fork: +15% Armament Aura [H] melee/weapon damage & +10% DR."},
	"a_obs_sense":   {"branch": "aura", "tier": 2, "name": "Sixth Sense",           "cost": 1, "requires": ["a_root"],        "keystone": false, "desc": "Right Fork: +1 extra Observation Dodge charge & 25% faster recharge."},
	"a_arm_break":   {"branch": "aura", "tier": 3, "name": "Conqueror's Impact",    "cost": 1, "requires": ["a_arm_power"],   "keystone": false, "desc": "Armament-coated strikes deal +35% Arcane Shield shatter."},
	"a_armor_mast":  {"branch": "aura", "tier": 3, "name": "Forged Bastion",        "cost": 1, "requires": ["a_arm_power"],   "keystone": false, "desc": "+10% extra Damage Reduction & +40 Max HP."},
	"a_blood_cd":    {"branch": "aura", "tier": 3, "name": "Ancient Bloodline",     "cost": 1, "requires": ["a_obs_sense"],   "keystone": false, "desc": "-30% Bloodline Racial Ability [Shift+V] cooldown & +25% potency."},
	"a_diplomat":    {"branch": "aura", "tier": 3, "name": "Silver-Tongue Envoy",   "cost": 1, "requires": ["a_obs_sense"],   "keystone": false, "desc": "Extra 15% merchant discount & +25% bonus Gold from duels/quests."},
	"a_key_sovereign":{"branch": "aura","tier": 4, "name": "KEYSTONE: Aura Sovereign","cost": 2,"requires": ["a_arm_break", "a_armor_mast"], "keystone": true, "desc": "Armament Aura grants +25% bonus damage & stun immunity on Heavy hits."},
	"a_key_sage":    {"branch": "aura", "tier": 4, "name": "KEYSTONE: Instinct Sage","cost": 2, "requires": ["a_blood_cd", "a_diplomat"],    "keystone": true, "desc": "+2 max Observation Dodges & dodging heals 10% HP."}
}

const LEAF_REFUND_GOLD := 15
const FULL_RESPEC_GOLD := 50

var skill_points: int = 3 # Start with 3 points so players immediately experience branching!
var unlocked_nodes: Dictionary = {} # node_id -> true

func grant_skill_points(amount: int) -> void:
	skill_points = maxi(0, skill_points + amount)
	skill_tree_changed.emit()

func has_skill(node_id: String) -> bool:
	return bool(unlocked_nodes.get(node_id, false))

func can_unlock(node_id: String, free_unlock: bool = false) -> Dictionary:
	if not NODES.has(node_id):
		return {"ok": false, "reason": "Unknown skill node '%s'." % node_id}
	if has_skill(node_id):
		return {"ok": false, "reason": "Already unlocked."}
	var n: Dictionary = NODES[node_id]
	for req in n["requires"]:
		if not has_skill(String(req)):
			var rname := String(NODES[String(req)]["name"])
			return {"ok": false, "reason": "Requires [%s] first." % rname}
	if not free_unlock and skill_points < int(n["cost"]):
		return {"ok": false, "reason": "Need %d Skill Point(s) (have %d)." % [int(n["cost"]), skill_points]}
	return {"ok": true, "reason": "Ready to unlock (Free)." if free_unlock else "Ready to unlock."}

func sync_progression_bonuses(progression: ProgressionSystem, heal_delta: bool = false) -> void:
	if progression == null:
		return
	var prev_hp := progression.skill_hp_bonus
	var prev_sp := progression.skill_spirit_bonus
	progression.skill_spirit_bonus = 25.0 if has_skill("p_root") else 0.0
	progression.skill_hp_bonus = 40.0 if has_skill("a_armor_mast") else 0.0
	progression.recompute_derived_pools()
	if heal_delta:
		if progression.skill_hp_bonus > prev_hp:
			progression.hp = minf(progression.max_hp, progression.hp + (progression.skill_hp_bonus - prev_hp))
		if progression.skill_spirit_bonus > prev_sp:
			progression.spirituality = minf(progression.max_spirituality, progression.spirituality + (progression.skill_spirit_bonus - prev_sp))
	progression.stats_changed.emit()

func unlock_node(node_id: String, progression: ProgressionSystem = null, free_unlock: bool = false) -> Dictionary:
	if not NODES.has(node_id):
		return {"ok": false, "reason": "Unknown skill node '%s'." % node_id}
	if has_skill(node_id):
		return {"ok": false, "reason": "Already unlocked."}
	var n: Dictionary = NODES[node_id]
	if not free_unlock:
		var chk := can_unlock(node_id)
		if not bool(chk["ok"]):
			return chk
		skill_points -= int(n["cost"])
	else:
		for req in n["requires"]:
			if not has_skill(String(req)):
				var rname := String(NODES[String(req)]["name"])
				return {"ok": false, "reason": "Requires [%s] first." % rname}
	unlocked_nodes[node_id] = true
	sync_progression_bonuses(progression, true)
	var msg := "UNLOCKED SKILL: [%s] — %s" % [n["name"], n["desc"]]
	skill_event.emit(msg)
	skill_tree_changed.emit()
	return {"ok": true, "message": msg}

func is_leaf_node(node_id: String) -> bool:
	if not has_skill(node_id):
		return false
	for other_id in unlocked_nodes.keys():
		if bool(unlocked_nodes[other_id]):
			var reqs: Array = NODES[other_id]["requires"]
			if reqs.has(node_id):
				return false # Another unlocked node depends on this parent!
	return true

func refund_leaf_node(node_id: String, progression: ProgressionSystem, free_respec: bool = false) -> Dictionary:
	if not has_skill(node_id):
		return {"ok": false, "message": "Node is not unlocked."}
	if not is_leaf_node(node_id):
		return {"ok": false, "message": "Cannot undo [%s] while a deeper branch node depends on it. Undo child nodes first or use Full Respec." % NODES[node_id]["name"]}
	if not free_respec and progression and progression.gold_pounds < LEAF_REFUND_GOLD:
		return {"ok": false, "message": "Need %dg to undo a single node (Free in Creative Mode)." % LEAF_REFUND_GOLD}
	if not free_respec and progression:
		progression.gold_pounds -= LEAF_REFUND_GOLD
	var n: Dictionary = NODES[node_id]
	unlocked_nodes.erase(node_id)
	skill_points += int(n["cost"])
	sync_progression_bonuses(progression, false)
	var msg := "Refunded [%s] (+%d Skill Point%s%s)." % [n["name"], int(n["cost"]), "" if int(n["cost"]) == 1 else "s", "" if free_respec else ", -%dg" % LEAF_REFUND_GOLD]
	skill_event.emit(msg)
	skill_tree_changed.emit()
	return {"ok": true, "message": msg}

func respec_all(progression: ProgressionSystem, free_respec: bool = false) -> Dictionary:
	if unlocked_nodes.is_empty():
		return {"ok": false, "message": "No skill nodes unlocked to reset."}
	if not free_respec and progression and progression.gold_pounds < FULL_RESPEC_GOLD:
		return {"ok": false, "message": "Need %dg for Full Skill Tree Respec (Free in Creative Mode)." % FULL_RESPEC_GOLD}
	if not free_respec and progression:
		progression.gold_pounds -= FULL_RESPEC_GOLD
	var refunded := 0
	for nid in unlocked_nodes.keys():
		if bool(unlocked_nodes[nid]):
			refunded += int(NODES[nid]["cost"])
	unlocked_nodes.clear()
	skill_points += refunded
	sync_progression_bonuses(progression, false)
	var msg := "FULL SKILL TREE RESPEC! Refunded %d Skill Points (%s)." % [refunded, "Free" if free_respec else "-%dg" % FULL_RESPEC_GOLD]
	skill_event.emit(msg)
	skill_tree_changed.emit()
	return {"ok": true, "message": msg}

# === LIVE COMBAT, MOBILITY, WAYPOINT, ARCANE & AURA MODIFIERS (ALL 45 NODES WIRED) ===
func get_melee_damage_mult(arm_active: bool = false) -> float:
	var m := 1.0
	if has_skill("c_root"): m += 0.10
	if has_skill("c_key_titan"): m += 0.20
	if arm_active and has_skill("a_arm_power"): m += 0.15
	if arm_active and has_skill("a_key_sovereign"): m += 0.25
	return m

func get_heavy_finisher_mult() -> float:
	return 1.25 if has_skill("c_heavy") else 1.0

func get_brawler_cooldown_mult() -> float:
	return 0.82 if has_skill("c_brawler") else 1.0

func get_guard_break_mult(is_hook_skill: bool = false, is_aerial: bool = false, arm_active: bool = false) -> float:
	var m := 1.0
	if has_skill("c_breaker"): m += 0.45
	if is_hook_skill and has_skill("g_snare"): m += 0.40
	if arm_active and has_skill("a_arm_break"): m += 0.35
	if is_aerial and has_skill("g_key_reaper"): m += 1.50
	return m

func get_torpor_mult(is_heavy: bool = false, is_hook_skill: bool = false) -> float:
	var m := 1.0
	if has_skill("c_heavy"): m += 0.20
	if is_heavy and has_skill("c_key_titan"): m += 0.45
	if is_hook_skill and has_skill("g_snare"): m += 0.25
	return m

func get_parry_window_bonus() -> float:
	return 0.06 if has_skill("c_parry") else 0.0

func get_parry_reflect_mult() -> float:
	return 1.35 if has_skill("c_parry") else 1.0

func get_perfect_dodge_counter_mult() -> float:
	return 1.50 if has_skill("c_dodge") else 1.35

func get_perfect_dodge_stamina_restore() -> float:
	return 35.0 if has_skill("c_dodge") else 25.0

func has_juggernaut_shockwave() -> bool:
	return has_skill("c_key_titan")

func has_blademaster_reset() -> bool:
	return has_skill("c_key_duelist")

func get_skill_damage_mult(key_name: String, active_slot: int = 0) -> float:
	var m := 1.0
	var any_s := (active_slot == 0)
	if key_name == "Z":
		if (any_s or active_slot in [1, 2]) and has_skill("c_root"): m += 0.18
		elif (any_s or active_slot == 3) and has_skill("g_root"): m += 0.18
		elif (any_s or active_slot == 4) and has_skill("p_root"): m += 0.18
	if key_name == "X":
		if (any_s or active_slot in [1, 2]) and has_skill("c_breaker"): m += 0.25
		elif (any_s or active_slot == 3) and has_skill("g_zip"): m += 0.25
		elif (any_s or active_slot == 4) and has_skill("p_distort"): m += 0.25
	if key_name == "C":
		if (any_s or active_slot in [1, 2]) and has_skill("c_slam"): m += 0.35
		elif (any_s or active_slot == 3) and has_skill("g_cyclone"): m += 0.35
		elif (any_s or active_slot == 4) and has_skill("p_domain"): m += 0.35
		if (any_s or active_slot == 4) and has_skill("p_key_cataclysm"): m += 0.60
	return m

func get_skill_radius_mult(key_name: String, active_slot: int = 0) -> float:
	var any_s := (active_slot == 0)
	if key_name == "C" and (((any_s or active_slot in [1, 2]) and has_skill("c_slam")) or ((any_s or active_slot == 4) and has_skill("p_domain"))):
		return 1.35
	return 1.0

func get_skill_knockback_mult(key_name: String, active_slot: int = 0) -> float:
	var any_s := (active_slot == 0)
	if key_name == "C" and (((any_s or active_slot in [1, 2]) and has_skill("c_slam")) or ((any_s or active_slot == 4) and has_skill("p_domain"))):
		return 1.35
	return 1.0

func get_spell_weave_duration() -> float:
	return 2.5 if has_skill("p_siphon") else 1.25

func get_merchant_price_mult() -> float:
	return get_merchant_discount_mult()

func get_skill_cooldown_mult() -> float:
	return 0.80 if has_skill("p_overload") else 1.0

func get_spell_weave_mult() -> float:
	return 1.50 if has_skill("p_weave") else 1.30

func has_spirit_siphon() -> bool:
	return has_skill("p_siphon")

func has_ritual_savant() -> bool:
	return has_skill("p_alchemy")

func has_cataclysm_burn() -> bool:
	return has_skill("p_key_cataclysm")

func has_archon_weave() -> bool:
	return has_skill("p_key_archon")

func get_grapple_range_mult() -> float:
	var m := 1.0
	if has_skill("g_root"): m += 0.15
	if has_skill("g_reach"): m += 0.35
	return m

func get_grapple_pull_mult() -> float:
	return 1.30 if has_skill("g_zip") else 1.0

func get_aim_glide_duration() -> float:
	if has_skill("g_key_wind"):
		return 15.0
	return 5.2 if has_skill("g_glide") else 2.6

func get_aim_glide_fall_speed() -> float:
	return -1.1 if has_skill("g_key_wind") else -2.4

func has_cyclone_pull() -> bool:
	return has_skill("g_cyclone")

func get_bullet_jump_mult() -> float:
	return 1.25 if has_skill("g_reach") else 1.0

func get_dodge_stamina_cost() -> float:
	return 12.6 if has_skill("g_wall") else 18.0

func get_aerial_damage_mult(is_aerial: bool) -> float:
	return 1.45 if (is_aerial and has_skill("g_key_reaper")) else 1.0

func get_move_speed_mult() -> float:
	var m := 1.0
	if has_skill("g_glide"): m += 0.15
	if has_skill("g_key_wind"): m += 0.25
	return m

func get_exploration_reward_mult() -> float:
	if has_skill("w_key_omni"):
		return 2.0
	return 1.25 if has_skill("w_root") else 1.0

func can_unawakened_blink() -> bool:
	return has_skill("w_blink")

func get_blink_range_mult() -> float:
	return 1.35 if has_skill("w_blink") else 1.0

func get_max_anchors_bonus() -> int:
	return 1 if has_skill("w_anchor") else 0

func get_blink_cooldown_mult() -> float:
	return 0.60 if has_skill("w_blink_cd") else 1.0

func has_blink_iframes() -> bool:
	return has_skill("w_blink_cd")

func has_rift_ambush() -> bool:
	return has_skill("w_blink_dmg")

func get_vehicle_speed_mult() -> float:
	return 1.20 if has_skill("w_compass") else 1.0

func get_waygate_discover_radius() -> float:
	return 15.0 if has_skill("w_compass") else 9.0

func get_waygate_heal_ratio() -> float:
	if has_skill("w_key_omni"):
		return 1.0
	return 0.50 if has_skill("w_recall") else 0.0

func has_void_blink_nova() -> bool:
	return has_skill("w_key_void")

func get_haki_xp_gain(base_xp: int = 1) -> int:
	if has_skill("a_root"):
		return maxi(base_xp + 1, int(ceil(float(base_xp) * 1.5)))
	return base_xp

func get_damage_reduction_bonus(arm_active: bool = false) -> float:
	var dr := 0.0
	if arm_active and has_skill("a_arm_power"): dr += 0.10
	if has_skill("a_armor_mast"): dr += 0.10
	return dr

func get_obs_bonus_dodges() -> int:
	return (1 if has_skill("a_obs_sense") else 0) + (2 if has_skill("a_key_sage") else 0)

func get_obs_recharge_mult() -> float:
	return 0.75 if has_skill("a_obs_sense") else 1.0

func get_racial_cooldown_mult() -> float:
	return 0.70 if has_skill("a_blood_cd") else 1.0

func get_racial_potency_mult() -> float:
	return 1.25 if has_skill("a_blood_cd") else 1.0

func get_merchant_discount_mult() -> float:
	return 0.85 if has_skill("a_diplomat") else 1.0

func get_quest_duel_gold_mult() -> float:
	return 1.25 if has_skill("a_diplomat") else 1.0

func has_sovereign_heavy_stagger() -> bool:
	return has_skill("a_key_sovereign")

func has_sage_dodge_heal() -> bool:
	return has_skill("a_key_sage")

func get_branch_nodes(branch_key: String) -> Array[String]:
	var out: Array[String] = []
	for nid in NODES.keys():
		if String(NODES[nid]["branch"]) == branch_key:
			out.append(String(nid))
	return out

# === TOP-20 SKILL TREE ROUTE PLANNER, SEARCH, MASTERY & BUILD SUMMARY APIS ===
const NODE_TACTICAL_TAGS := {
	# Branch 1: Vanguard & Brawler
	"c_root":        ["Combat", "Root", "Active Skill", "Damage"],
	"c_heavy":       ["Combat", "Torpor", "Heavy", "Damage"],
	"c_brawler":     ["Combat", "Cooldown", "Speed", "Brawler"],
	"c_breaker":     ["Combat", "Notable", "Active Skill", "Guard Break"],
	"c_slam":        ["Combat", "Notable", "Active Skill", "AoE"],
	"c_parry":       ["Combat", "Notable", "Crit/Parry", "Parry"],
	"c_dodge":       ["Combat", "Notable", "Crit/Parry", "Dodge", "Stamina"],
	"c_key_titan":   ["Combat", "Keystone", "Torpor", "AoE", "Heavy", "Damage"],
	"c_key_duelist": ["Combat", "Keystone", "Active Skill", "Crit/Parry", "Dodge", "Cooldown"],

	# Branch 2: Grapple & Acrobatics
	"g_root":        ["Grapple", "Root", "Active Skill", "Grapple/Glide"],
	"g_zip":         ["Grapple", "Active Skill", "Grapple/Glide", "Speed"],
	"g_glide":       ["Grapple", "Grapple/Glide", "Speed"],
	"g_cyclone":     ["Grapple", "Notable", "Active Skill", "Grapple/Glide", "AoE"],
	"g_snare":       ["Grapple", "Notable", "Grapple/Glide", "Guard Break", "Torpor"],
	"g_reach":       ["Grapple", "Notable", "Grapple/Glide", "Speed"],
	"g_wall":        ["Grapple", "Notable", "Grapple/Glide", "Dodge", "Stamina"],
	"g_key_reaper":  ["Grapple", "Keystone", "Grapple/Glide", "Guard Break", "Damage"],
	"g_key_wind":    ["Grapple", "Keystone", "Grapple/Glide", "Speed"],

	# Branch 3: Waypoint & Astral Mobility
	"w_root":        ["Waypoint", "Root", "Economy"],
	"w_blink":       ["Waypoint", "Active Skill", "Blink", "Speed"],
	"w_anchor":      ["Waypoint", "Active Skill", "Economy", "Utility"],
	"w_blink_cd":    ["Waypoint", "Notable", "Active Skill", "Blink", "Cooldown", "Dodge"],
	"w_blink_dmg":   ["Waypoint", "Notable", "Active Skill", "Blink", "Crit/Parry", "Damage"],
	"w_compass":     ["Waypoint", "Notable", "Speed", "Economy"],
	"w_recall":      ["Waypoint", "Notable", "Heal", "Stamina", "Utility"],
	"w_key_void":    ["Waypoint", "Keystone", "Active Skill", "Blink", "AoE", "Cooldown"],
	"w_key_omni":    ["Waypoint", "Keystone", "Heal", "Economy", "Utility"],

	# Branch 4: Arcane Pathway & Spell-Weaving
	"p_root":        ["Arcane", "Root", "Active Skill", "Spirit/Weave"],
	"p_distort":     ["Arcane", "Active Skill", "Spirit/Weave", "AoE", "Damage"],
	"p_weave":       ["Arcane", "Spirit/Weave", "Damage"],
	"p_domain":      ["Arcane", "Notable", "Active Skill", "Spirit/Weave", "AoE"],
	"p_overload":    ["Arcane", "Notable", "Active Skill", "Spirit/Weave", "Cooldown"],
	"p_siphon":      ["Arcane", "Notable", "Spirit/Weave"],
	"p_alchemy":     ["Arcane", "Notable", "Spirit/Weave", "Heal", "Economy"],
	"p_key_cataclysm":["Arcane", "Keystone", "Active Skill", "Spirit/Weave", "AoE", "Damage"],
	"p_key_archon":  ["Arcane", "Keystone", "Spirit/Weave", "Heal", "Damage"],

	# Branch 5: Aura (Haki), Bloodline & Survival
	"a_root":        ["Aura", "Root", "Aura/Defense", "Economy"],
	"a_arm_power":   ["Aura", "Aura/Defense", "Damage"],
	"a_obs_sense":   ["Aura", "Aura/Defense", "Crit/Parry", "Dodge"],
	"a_arm_break":   ["Aura", "Notable", "Aura/Defense", "Guard Break"],
	"a_armor_mast":  ["Aura", "Notable", "Aura/Defense", "Heal"],
	"a_blood_cd":    ["Aura", "Notable", "Active Skill", "Aura/Defense", "Cooldown"],
	"a_diplomat":    ["Aura", "Notable", "Economy"],
	"a_key_sovereign":["Aura", "Keystone", "Aura/Defense", "Damage"],
	"a_key_sage":    ["Aura", "Keystone", "Aura/Defense", "Crit/Parry", "Dodge", "Heal"]
}

func get_unlock_path(target_node_id: String) -> Array[String]:
	var path: Array[String] = []
	if not NODES.has(target_node_id) or has_skill(target_node_id):
		return path
	var visited: Dictionary = {}
	_collect_missing_path_dfs(target_node_id, visited, path)
	return path

func _collect_missing_path_dfs(node_id: String, visited: Dictionary, out_path: Array[String]) -> void:
	if visited.has(node_id) or not NODES.has(node_id) or has_skill(node_id):
		return
	visited[node_id] = true
	var n: Dictionary = NODES[node_id] as Dictionary
	var reqs: Array = n.get("requires", []) as Array
	for req_raw in reqs:
		var req_id: String = String(req_raw)
		_collect_missing_path_dfs(req_id, visited, out_path)
	out_path.append(node_id)

func get_unlock_path_cost(target_node_id: String) -> int:
	var path: Array[String] = get_unlock_path(target_node_id)
	var total: int = 0
	for nid: String in path:
		if NODES.has(nid):
			var n: Dictionary = NODES[nid] as Dictionary
			total += int(n.get("cost", 1))
	return total

func unlock_path_to(target_node_id: String, progression: ProgressionSystem = null, free_unlock: bool = false) -> Dictionary:
	if not NODES.has(target_node_id):
		return {
			"ok": false,
			"spent": 0,
			"required": 0,
			"missing_points": 0,
			"path": [] as Array[String],
			"message": "Unknown skill node '%s'." % target_node_id
		}
	var target_data: Dictionary = NODES[target_node_id] as Dictionary
	var target_name: String = String(target_data.get("name", target_node_id))
	if has_skill(target_node_id):
		return {
			"ok": false,
			"spent": 0,
			"required": 0,
			"missing_points": 0,
			"path": [] as Array[String],
			"message": "[%s] is already unlocked." % target_name
		}
	var path: Array[String] = get_unlock_path(target_node_id)
	if path.is_empty():
		return {
			"ok": false,
			"spent": 0,
			"required": 0,
			"missing_points": 0,
			"path": [] as Array[String],
			"message": "No unlock path found for [%s]." % target_name
		}
	var total_cost: int = 0 if free_unlock else get_unlock_path_cost(target_node_id)
	if not free_unlock and skill_points < total_cost:
		var missing: int = total_cost - skill_points
		return {
			"ok": false,
			"spent": 0,
			"required": total_cost,
			"missing_points": missing,
			"path": path,
			"message": "Need %d Skill Point(s) to unlock route to [%s] (%d more needed)." % [total_cost, target_name, missing]
		}

	if not free_unlock:
		skill_points -= total_cost
	var unlocked_names: Array[String] = []
	for nid: String in path:
		unlocked_nodes[nid] = true
		var nd: Dictionary = NODES[nid] as Dictionary
		unlocked_names.append(String(nd.get("name", nid)))
	sync_progression_bonuses(progression, true)

	var msg: String = ""
	if path.size() == 1:
		msg = "UNLOCKED SKILL: [%s] — %s" % [target_name, String(target_data.get("desc", ""))]
	else:
		msg = "UNLOCKED ROUTE (%d nodes, %d SP): %s" % [path.size(), total_cost, " -> ".join(unlocked_names)]
	skill_event.emit(msg)
	skill_tree_changed.emit()
	return {
		"ok": true,
		"unlocked": path,
		"spent": total_cost,
		"message": msg
	}

func get_node_tags(node_id: String) -> Array[String]:
	var tags: Array[String] = []
	if not NODES.has(node_id):
		return tags
	if NODE_TACTICAL_TAGS.has(node_id):
		var raw_tags: Array = NODE_TACTICAL_TAGS[node_id] as Array
		for t_raw in raw_tags:
			tags.append(String(t_raw))
		return tags
	var n: Dictionary = NODES[node_id] as Dictionary
	var branch: String = String(n.get("branch", ""))
	if not branch.is_empty():
		tags.append(branch.capitalize())
	if bool(n.get("keystone", false)):
		tags.append("Keystone")
	elif int(n.get("tier", 1)) == 3:
		tags.append("Notable")
	elif int(n.get("tier", 1)) == 1:
		tags.append("Root")
	return tags

func search_nodes(query: String, branch_filter: String = "") -> Array[String]:
	var out: Array[String] = []
	var bf: String = branch_filter.strip_edges().to_lower()
	var filter_branch: bool = not bf.is_empty() and bf != "all"
	var q: String = query.strip_edges().to_lower()
	var tokens: PackedStringArray = PackedStringArray()
	if not q.is_empty():
		tokens = q.split(" ", false)

	for bkey: String in BRANCH_ORDER:
		if filter_branch and bkey != bf:
			continue
		var bnodes: Array[String] = get_branch_nodes(bkey)
		for tier_num: int in [1, 2, 3, 4]:
			for nid: String in bnodes:
				var n: Dictionary = NODES[nid] as Dictionary
				if int(n.get("tier", 1)) != tier_num:
					continue
				if q.is_empty():
					out.append(nid)
					continue
				var tags: Array[String] = get_node_tags(nid)
				var branch_title: String = String(BRANCH_TITLES.get(bkey, bkey))
				var corpus: String = "%s %s %s %s %s %s" % [
					nid.to_lower(),
					String(n.get("name", "")).to_lower(),
					String(n.get("desc", "")).to_lower(),
					bkey.to_lower(),
					branch_title.to_lower(),
					" ".join(tags).to_lower()
				]
				var matched: bool = corpus.contains(q)
				if not matched and tokens.size() > 1:
					matched = true
					for tok: String in tokens:
						if not corpus.contains(tok):
							matched = false
							break
				if matched:
					out.append(nid)
	return out

func get_branch_mastery_progress(branch: String) -> Dictionary:
	var title: String = String(BRANCH_TITLES.get(branch, branch.capitalize()))
	var branch_nodes: Array[String] = get_branch_nodes(branch)
	var total: int = branch_nodes.size()
	var unlocked: int = 0
	var keystones_total: int = 0
	var keystones_unlocked: int = 0
	for nid: String in branch_nodes:
		var n: Dictionary = NODES[nid] as Dictionary
		var is_ks: bool = bool(n.get("keystone", false))
		if is_ks:
			keystones_total += 1
		if has_skill(nid):
			unlocked += 1
			if is_ks:
				keystones_unlocked += 1
	var ratio: float = float(unlocked) / float(maxi(1, total)) if total > 0 else 0.0
	var mastered: bool = total > 0 and unlocked >= total
	return {
		"branch": branch,
		"title": title,
		"unlocked": unlocked,
		"total": total,
		"ratio": ratio,
		"keystones_unlocked": keystones_unlocked,
		"keystones_total": keystones_total,
		"mastered": mastered
	}

func get_build_summary(progression: ProgressionSystem = null) -> Dictionary:
	var branch_progress: Dictionary = {}
	var unlocked_count: int = 0
	var dominant_branch: String = ""
	var dominant_count: int = -1
	var secondary_branch: String = ""
	var secondary_count: int = 0

	for bkey: String in BRANCH_ORDER:
		var prog_dict: Dictionary = get_branch_mastery_progress(bkey)
		branch_progress[bkey] = prog_dict
		var cnt: int = int(prog_dict.get("unlocked", 0))
		unlocked_count += cnt
		if cnt > dominant_count:
			if dominant_count > 0:
				secondary_branch = dominant_branch
				secondary_count = dominant_count
			dominant_branch = bkey
			dominant_count = cnt
		elif cnt > secondary_count:
			secondary_branch = bkey
			secondary_count = cnt

	if unlocked_count == 0:
		dominant_branch = ""
		secondary_branch = ""

	var active_keystones: Array[String] = []
	var active_keystone_names: Array[String] = []
	for bkey: String in BRANCH_ORDER:
		for nid: String in get_branch_nodes(bkey):
			var n: Dictionary = NODES[nid] as Dictionary
			if bool(n.get("keystone", false)) and has_skill(nid):
				active_keystones.append(nid)
				active_keystone_names.append(String(n.get("name", nid)))

	var archetype_title: String = _derive_archetype_title(unlocked_count, dominant_branch, secondary_branch, secondary_count, active_keystones)
	var stats: Dictionary = {
		"melee_damage_mult": get_melee_damage_mult(),
		"heavy_finisher_mult": get_heavy_finisher_mult(),
		"brawler_cooldown_mult": get_brawler_cooldown_mult(),
		"skill_cooldown_mult": get_skill_cooldown_mult(),
		"spell_weave_mult": get_spell_weave_mult(),
		"grapple_range_mult": get_grapple_range_mult(),
		"move_speed_mult": get_move_speed_mult(),
		"damage_reduction_bonus": get_damage_reduction_bonus(),
		"obs_bonus_dodges": get_obs_bonus_dodges(),
		"exploration_reward_mult": get_exploration_reward_mult(),
		"merchant_discount_mult": get_merchant_discount_mult(),
		"quest_duel_gold_mult": get_quest_duel_gold_mult(),
		"skill_hp_bonus": 40.0 if has_skill("a_armor_mast") else 0.0,
		"skill_spirit_bonus": 25.0 if has_skill("p_root") else 0.0
	}

	var seq_rank: int = progression.sequence_rank if progression != null else 10
	var pathway_name: String = progression.pathway if progression != null else "Unawakened Mortal"
	var mastery_ratio: float = float(unlocked_count) / float(maxi(1, NODES.size()))
	var seq_tier: String = "Mortal Initiate"
	if seq_rank <= 0:
		seq_tier = "Apex Sovereign (Seq 0)"
	elif seq_rank <= 3:
		seq_tier = "High Sequence Saint (Seq %d)" % seq_rank
	elif seq_rank <= 6:
		seq_tier = "Mid Sequence Ascendant (Seq %d)" % seq_rank
	elif seq_rank <= 9:
		seq_tier = "Low Sequence Awakened (Seq %d)" % seq_rank

	var resonance_bonus_pct: int = maxi(0, (10 - seq_rank) * 5) + unlocked_count * 2
	var seq_summary: String = ""
	if seq_rank >= 10:
		seq_summary = "%s · %d/%d Nodes | +%d%% Martial Resonance (Awaken Shrine [E] for Seq 9->0)" % [
			pathway_name, unlocked_count, NODES.size(), unlocked_count * 2
		]
	else:
		seq_summary = "Seq %d · %s | %d/%d Nodes | +%d%% Pathway Resonance" % [
			seq_rank, pathway_name, unlocked_count, NODES.size(), resonance_bonus_pct
		]

	var sequence_synergy: Dictionary = {
		"sequence_rank": seq_rank,
		"pathway": pathway_name,
		"synergy_tier": seq_tier,
		"mastery_ratio": mastery_ratio,
		"resonance_bonus_pct": resonance_bonus_pct,
		"summary": seq_summary
	}

	return {
		"unlocked_count": unlocked_count,
		"total_nodes": NODES.size(),
		"skill_points": skill_points,
		"dominant_branch": dominant_branch,
		"archetype_title": archetype_title,
		"active_keystones": active_keystones,
		"active_keystone_names": active_keystone_names,
		"branch_progress": branch_progress,
		"stats": stats,
		"sequence_synergy": sequence_synergy,
		"sequence_summary": seq_summary
	}

func _derive_archetype_title(
	unlocked_count: int,
	dominant_branch: String,
	secondary_branch: String,
	secondary_count: int,
	active_keystones: Array[String]
) -> String:
	if unlocked_count == 0:
		return "Unawakened Wanderer"
	if unlocked_count >= NODES.size():
		return "Grand Astral Paragon"
	if active_keystones.size() >= 3:
		return "Transcendent Polymath"
	if active_keystones.size() == 1:
		var ks_titles := {
			"c_key_titan": "Juggernaut Vanguard",
			"c_key_duelist": "Blademaster Duelist",
			"g_key_reaper": "Sky Reaper Acrobat",
			"g_key_wind": "Gale King Pathfinder",
			"w_key_void": "Rift Lord Strider",
			"w_key_omni": "Omnipresent Cartographer",
			"p_key_cataclysm": "Cataclysm Arcanist",
			"p_key_archon": "Archon Spell-Weaver",
			"a_key_sovereign": "Aura Sovereign",
			"a_key_sage": "Instinct Sage"
		}
		var kid: String = active_keystones[0]
		if ks_titles.has(kid):
			return String(ks_titles[kid])
	if active_keystones.size() == 2:
		var branch_labels := {
			"combat": "Vanguard",
			"grapple": "Acrobat",
			"waypoint": "Wayfarer",
			"arcane": "Arcanist",
			"aura": "Sentinel"
		}
		if not secondary_branch.is_empty() and secondary_count >= 3:
			return "%s-%s Ascendant" % [
				String(branch_labels.get(dominant_branch, "Vanguard")),
				String(branch_labels.get(secondary_branch, "Arcanist"))
			]
	var single_titles := {
		"combat": "Iron Vanguard",
		"grapple": "Skyline Tether-Runner",
		"waypoint": "Astral Cartographer",
		"arcane": "Pathway Spell-Weaver",
		"aura": "Awakened Aura Guardian"
	}
	if not secondary_branch.is_empty() and secondary_count >= 2:
		var short_labels := {
			"combat": "Vanguard",
			"grapple": "Tether",
			"waypoint": "Astral",
			"arcane": "Arcane",
			"aura": "Aura"
		}
		return "%s-%s Hybrid" % [
			String(short_labels.get(dominant_branch, "Vanguard")),
			String(short_labels.get(secondary_branch, "Arcane"))
		]
	return String(single_titles.get(dominant_branch, "Initiate Adventurer"))

