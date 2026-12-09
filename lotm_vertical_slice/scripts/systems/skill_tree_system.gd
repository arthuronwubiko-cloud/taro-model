class_name SkillTreeSystem
extends Node

## Deep 5-Branch / 45-Node Skill Tree System (Researched from Top 50 RPGs: Path of Exile,
## Cyberpunk 2077 2.0, Borderlands 3, Diablo IV, FFX, Skyrim, Baldur's Gate 3, Ghost of Tsushima):
## - 5 Pillars: Combat & Brawler, Grapple & Acrobatics, Waypoint & Astral Mobility, Arcane Pathway, Aura & Bloodline
## - True DAG branching (Root -> Tier 2 Fork -> Tier 3 Specialization -> Tier 4 Build-Defining Keystones)
## - All Special Attacks ([Z]/[X]/[C]), Grapple Arts, Waypoint/Blink Arts & Aura Mastery grow from this tree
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
	"c_slam":        {"branch": "combat", "tier": 3, "name": "Seismic Finisher",    "cost": 1, "requires": ["c_heavy"],       "keystone": false, "desc": "Unlocks [C] Ground Slam AoE (+35% radius & knockback)."},
	"c_parry":       {"branch": "combat", "tier": 3, "name": "Iron Reflexes",       "cost": 1, "requires": ["c_brawler"],     "keystone": false, "desc": "Widens Critical Parry [F] window & +35% reflected parry damage."},
	"c_dodge":       {"branch": "combat", "tier": 3, "name": "Phantom Footwork",    "cost": 1, "requires": ["c_brawler"],     "keystone": false, "desc": "Perfect Dodge [Q] grants +50% counter damage & restores +35 Stamina."},
	"c_key_titan":   {"branch": "combat", "tier": 4, "name": "KEYSTONE: Juggernaut","cost": 2, "requires": ["c_breaker", "c_slam"],  "keystone": true, "desc": "Every 3rd combo hit unleashes a shockwave (+40% DMG, massive Torpor)."},
	"c_key_duelist": {"branch": "combat", "tier": 4, "name": "KEYSTONE: Blademaster","cost": 2,"requires": ["c_parry", "c_dodge"],   "keystone": true, "desc": "Parries & Perfect Dodges reset [Z]/[X] cooldowns and boost crit +30%."},

	# === BRANCH 2: GRAPPLE & ACROBATICS (9) ===
	"g_root":        {"branch": "grapple", "tier": 1, "name": "Tether Mastery",     "cost": 1, "requires": [],                "keystone": false, "desc": "Unlocks [Z] Reel Pull special & +15% Grappling Hook range."},
	"g_zip":         {"branch": "grapple", "tier": 2, "name": "Kinetic Zip-Slam",   "cost": 1, "requires": ["g_root"],        "keystone": false, "desc": "Left Fork: Unlocks [X] Zip Slam (+30% pull speed & aerial slam DMG)."},
	"g_glide":       {"branch": "grapple", "tier": 2, "name": "Thermal Aim-Glide",  "cost": 1, "requires": ["g_root"],        "keystone": false, "desc": "Right Fork: Doubles Aim-Glide duration & +15% sprint/parkour speed."},
	"g_cyclone":     {"branch": "grapple", "tier": 3, "name": "Tether Cyclone",     "cost": 1, "requires": ["g_zip"],         "keystone": false, "desc": "Unlocks [C] Tether Cyclone AoE pulling foes inward for heavy burst."},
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
	"p_domain":      {"branch": "arcane", "tier": 3, "name": "Domain Expansion",    "cost": 1, "requires": ["p_distort"],     "keystone": false, "desc": "Unlocks [C] Pathway Domain Burst (+35% radius & heavy knockback)."},
	"p_overload":    {"branch": "arcane", "tier": 3, "name": "Astral Overload",     "cost": 1, "requires": ["p_distort"],     "keystone": false, "desc": "-20% cooldown on all [Z]/[X]/[C] Pathway Skills."},
	"p_siphon":      {"branch": "arcane", "tier": 3, "name": "Spirit Siphon",       "cost": 1, "requires": ["p_weave"],       "keystone": false, "desc": "Melee hits restore +8 Spirituality & extend Spell-Weave window."},
	"p_alchemy":     {"branch": "arcane", "tier": 3, "name": "Ritual Savant",       "cost": 1, "requires": ["p_weave"],       "keystone": false, "desc": "Cauldron Potions grant +50% bonus Max Spirituality & instant heal."},
	"p_key_cataclysm":{"branch": "arcane","tier": 4, "name": "KEYSTONE: Cataclysm", "cost": 2, "requires": ["p_domain", "p_overload"], "keystone": true, "desc": "[C] Domain Burst deals +60% damage & ignites all foes in range."},
	"p_key_archon":  {"branch": "arcane", "tier": 4, "name": "KEYSTONE: Archon",    "cost": 2, "requires": ["p_siphon", "p_alchemy"],  "keystone": true, "desc": "Every Spell-Weave restores HP & grants +25% all damage for 5s."},

	# === BRANCH 5: AURA (HAKI), BLOODLINE & SURVIVAL (9) ===
	"a_root":        {"branch": "aura", "tier": 1, "name": "Awakened Will",         "cost": 1, "requires": [],                "keystone": false, "desc": "+50% faster Armament [H] & Observation [K] XP leveling."},
	"a_arm_power":   {"branch": "aura", "tier": 2, "name": "Obsidian Hardening",    "cost": 1, "requires": ["a_root"],        "keystone": false, "desc": "Left Fork: +15% Armament Aura [H] melee/weapon damage & +10% DR."},
	"a_obs_sense":   {"branch": "aura", "tier": 2, "name": "Sixth Sense",           "cost": 1, "requires": ["a_root"],        "keystone": false, "desc": "Right Fork: +1 extra Observation Dodge charge & 25% faster recharge."},
	"a_arm_break":   {"branch": "aura", "tier": 3, "name": "Conqueror's Impact",    "cost": 1, "requires": ["a_arm_power"],   "keystone": false, "desc": "Armament-coated strikes deal +35% Arcane Shield shatter."},
	"a_armor_mast":  {"branch": "aura", "tier": 3, "name": "Forged Bastion",        "cost": 1, "requires": ["a_arm_power"],   "keystone": false, "desc": "+10% extra Damage Reduction & +60 Max HP from equipped Armor."},
	"a_blood_cd":    {"branch": "aura", "tier": 3, "name": "Ancient Bloodline",     "cost": 1, "requires": ["a_obs_sense"],   "keystone": false, "desc": "-30% Bloodline Racial Ability [V] cooldown & +25% potency."},
	"a_diplomat":    {"branch": "aura", "tier": 3, "name": "Silver-Tongue Envoy",   "cost": 1, "requires": ["a_obs_sense"],   "keystone": false, "desc": "Extra 15% merchant discount & +25% bonus Gold from duels/quests."},
	"a_key_sovereign":{"branch": "aura","tier": 4, "name": "KEYSTONE: Aura Sovereign","cost": 2,"requires": ["a_arm_break", "a_armor_mast"], "keystone": true, "desc": "Armament Aura grants +25% bonus damage & stun immunity on Heavy hits."},
	"a_key_sage":    {"branch": "aura", "tier": 4, "name": "KEYSTONE: Instinct Sage","cost": 2, "requires": ["a_blood_cd", "a_diplomat"],    "keystone": true, "desc": "+2 max Observation Dodges & dodging heals 10% HP."}
}

const LEAF_REFUND_GOLD := 15
const FULL_RESPEC_GOLD := 50

var skill_points: int = 3 # Start with 3 points so players immediately experience branching!
var unlocked_nodes: Dictionary = {} # node_id -> true

func grant_skill_points(amount: int) -> void:
	skill_points += amount
	skill_tree_changed.emit()

func has_skill(node_id: String) -> bool:
	return bool(unlocked_nodes.get(node_id, false))

func can_unlock(node_id: String) -> Dictionary:
	if not NODES.has(node_id):
		return {"ok": false, "reason": "Unknown skill node '%s'." % node_id}
	if has_skill(node_id):
		return {"ok": false, "reason": "Already unlocked."}
	var n: Dictionary = NODES[node_id]
	for req in n["requires"]:
		if not has_skill(String(req)):
			var rname := String(NODES[String(req)]["name"])
			return {"ok": false, "reason": "Requires [%s] first." % rname}
	if skill_points < int(n["cost"]):
		return {"ok": false, "reason": "Need %d Skill Point(s) (have %d)." % [int(n["cost"]), skill_points]}
	return {"ok": true, "reason": "Ready to unlock."}

func sync_progression_bonuses(progression: ProgressionSystem, heal_delta: bool = false) -> void:
	if progression == null:
		return
	var prev_hp := progression.skill_hp_bonus
	var prev_sp := progression.skill_spirit_bonus
	progression.skill_spirit_bonus = 25.0 if has_skill("p_root") else 0.0
	progression.skill_hp_bonus = 60.0 if has_skill("a_armor_mast") else 0.0
	progression.recompute_derived_pools()
	if heal_delta:
		if progression.skill_hp_bonus > prev_hp:
			progression.hp = minf(progression.max_hp, progression.hp + (progression.skill_hp_bonus - prev_hp))
		if progression.skill_spirit_bonus > prev_sp:
			progression.spirituality = minf(progression.max_spirituality, progression.spirituality + (progression.skill_spirit_bonus - prev_sp))
	progression.stats_changed.emit()

func unlock_node(node_id: String, progression: ProgressionSystem = null) -> Dictionary:
	var chk := can_unlock(node_id)
	if not bool(chk["ok"]):
		return chk
	var n: Dictionary = NODES[node_id]
	skill_points -= int(n["cost"])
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
func get_melee_damage_mult() -> float:
	var m := 1.0
	if has_skill("c_root"): m += 0.10
	if has_skill("c_key_titan"): m += 0.20
	if has_skill("a_arm_power"): m += 0.15
	if has_skill("a_key_sovereign"): m += 0.25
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

func get_skill_damage_mult(key_name: String) -> float:
	var m := 1.0
	if key_name == "Z" and (has_skill("c_root") or has_skill("p_root") or has_skill("g_root")): m += 0.18
	if key_name == "X" and (has_skill("c_breaker") or has_skill("p_distort") or has_skill("g_zip")): m += 0.25
	if key_name == "C" and (has_skill("c_slam") or has_skill("p_domain") or has_skill("g_cyclone")): m += 0.35
	if key_name == "C" and has_skill("p_key_cataclysm"): m += 0.60
	return m

func get_skill_radius_mult(key_name: String) -> float:
	if key_name == "C" and (has_skill("c_slam") or has_skill("p_domain")):
		return 1.35
	return 1.0

func get_skill_knockback_mult(key_name: String) -> float:
	if key_name == "C" and (has_skill("c_slam") or has_skill("p_domain")):
		return 1.35
	return 1.0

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

func get_damage_reduction_bonus() -> float:
	var dr := 0.0
	if has_skill("a_arm_power"): dr += 0.10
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
