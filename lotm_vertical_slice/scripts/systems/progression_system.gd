class_name ProgressionSystem
extends Node

## Level 1-500 progression, Blox Fruits 1-stat-at-a-time allocation (up to 7,000),
## monster tier stat point drops, and Unawakened Mortal -> Arcane Path awakening.

signal stats_changed()
signal leveled_up(new_level: int)
signal pathway_awakened(pathway_name: String, sequence_rank: int)

const MAX_LEVEL := 500
const MAX_STAT_PERFECTION := 7000
const STAT_CAP_PER_LEVEL := 14

const MONSTER_TIER_STAT_DROPS := {
	"Weak": 2,
	"Small": 5,
	"Medium": 18,
	"Hard": 17,
	"Boss": 50
}

const MONSTER_TIER_GEM_DROP_CHANCE := {
	"Weak": 0.02,
	"Small": 0.04,
	"Medium": 0.08,
	"Hard": 0.15,
	"Boss": 0.35
}
const RACE_REROLL_GEM_COST := 3

## --- 100 HP baseline -------------------------------------------------------
## Every character begins at exactly 100 Max HP (Level 1, Human, no gear, base stats).
## All other HP sources are tuned as percentages of this baseline so numbers stay readable:
##   +5 HP per level, +1 HP per Strength point and +0.5 HP per Stamina point above 10,
##   race bonus (-10..+35), armor (+10..+150) and skill-tree keystones (+40).
const BASE_MAX_HP := 100.0
const HP_PER_LEVEL := 5.0
const HP_PER_STRENGTH := 1.0
const HP_PER_STAMINA := 0.5
const MIN_MAX_HP := 50.0

var character_name: String = "Adebayo Ogunleye"
var culture: String = "Yoruba"
var starter_attire: String = "Woven Agbada & Fila"
var race_name: String = "Human"
var pathway: String = "Unawakened Mortal"
var sequence_rank: int = 10 # 10 = Unawakened Mortal, 9..0 = Arcane Sequences
var line_of_work: String = "Blacksmith"

var level: int = 1
var xp: int = 0
var unspent_stat_points: int = 10
var gold_pounds: int = 150
var race_gems: int = 0 # Rare currency dropped by fighting & bosses; required to reroll race

var stats := {
	"Strength": 10,
	"Stamina": 10,
	"Charisma": 10,
	"Luck": 10,
	"Codesses": 10
}

var max_hp: float = BASE_MAX_HP
var hp: float = BASE_MAX_HP
var max_stamina: float = 100.0
var stamina: float = 100.0
var max_spirituality: float = 80.0
var spirituality: float = 80.0

# Additive bonus sources tracked explicitly so recompute_derived_pools() never overwrites Race, Armor, Skill Tree, or Alchemy bonuses
var race_hp_bonus: float = 0.0
var race_spirit_bonus: float = 0.0
var armor_hp_bonus: float = 0.0
var skill_hp_bonus: float = 0.0
var skill_spirit_bonus: float = 0.0
var alchemy_spirit_bonus: float = 0.0
var breakthrough_hp_bonus: float = 0.0
var breakthrough_spirit_bonus: float = 0.0
var xp_multiplier_bonus: float = 1.0

func sync_race_bonuses(rname: String) -> void:
	race_name = rname
	race_hp_bonus = 0.0
	race_spirit_bonus = 0.0
	for r in GameCatalog.RACE_WEIGHTS:
		if String(r["name"]) == rname:
			race_hp_bonus = float(r["hp_bonus"])
			race_spirit_bonus = float(r["spirit_bonus"])
			break
	recompute_derived_pools()

func apply_character_profile(profile: Dictionary) -> void:
	character_name = String(profile.get("name", character_name))
	culture = String(profile.get("culture", culture))
	starter_attire = String(profile.get("attire", starter_attire))
	race_name = String(profile.get("race", "Human"))
	pathway = String(profile.get("pathway", "Unawakened Mortal"))
	line_of_work = String(profile.get("line_of_work", "Blacksmith"))
	sequence_rank = 10 if pathway == "Unawakened Mortal" else 9

	sync_race_bonuses(race_name)
	if profile.has("hp_bonus"):
		race_hp_bonus = float(profile.get("hp_bonus", race_hp_bonus))
	if profile.has("spirit_bonus"):
		race_spirit_bonus = float(profile.get("spirit_bonus", race_spirit_bonus))
	recompute_derived_pools()
	hp = max_hp
	stamina = max_stamina
	spirituality = max_spirituality
	stats_changed.emit()

func get_current_stat_cap() -> int:
	return mini(MAX_STAT_PERFECTION, level * STAT_CAP_PER_LEVEL + 10)

func allocate_stat(stat_name: String, amount: int = 1) -> bool:
	if not stats.has(stat_name) or unspent_stat_points < amount or amount <= 0:
		return false
	var cap := get_current_stat_cap()
	if int(stats[stat_name]) + amount > cap:
		return false
	stats[stat_name] = int(stats[stat_name]) + amount
	unspent_stat_points -= amount
	recompute_derived_pools()
	stats_changed.emit()
	return true

func grant_monster_kill_reward(tier: String) -> Dictionary:
	var stat_drop := int(MONSTER_TIER_STAT_DROPS.get(tier, 2))
	var xp_gain := stat_drop * 12
	var gold_gain := stat_drop * 4
	unspent_stat_points += stat_drop
	gold_pounds += gold_gain
	var gems_dropped := 0
	var drop_chance := float(MONSTER_TIER_GEM_DROP_CHANCE.get(tier, 0.02))
	if randf() < drop_chance:
		gems_dropped = 1
		race_gems += gems_dropped
	add_xp(xp_gain)
	stats_changed.emit()
	return {"stat_points": stat_drop, "xp": xp_gain, "gold": gold_gain, "gems": gems_dropped}

func reroll_race_with_gems() -> Dictionary:
	if race_gems < RACE_REROLL_GEM_COST:
		return {
			"ok": false,
			"message": "Need %d Race Gems to reroll (you have %d). Fight monsters & bosses for rare drops!" % [RACE_REROLL_GEM_COST, race_gems]
		}
	race_gems -= RACE_REROLL_GEM_COST
	var rolled := GameCatalog.roll_weighted_race()
	sync_race_bonuses(String(rolled["name"]))
	stats_changed.emit()
	return {
		"ok": true,
		"race": race_name,
		"lineage": String(rolled.get("lineage", "")),
		"message": "Spent %d Race Gems! Reborn as %s." % [RACE_REROLL_GEM_COST, race_name]
	}

func add_xp(amount: int) -> void:
	var scaled_amount := int(round(float(amount) * xp_multiplier_bonus))
	xp += scaled_amount
	while level < MAX_LEVEL and xp >= get_xp_for_next_level():
		xp -= get_xp_for_next_level()
		level += 1
		unspent_stat_points += 3
		recompute_derived_pools()
		hp = max_hp
		stamina = max_stamina
		spirituality = max_spirituality
		leveled_up.emit(level)

func get_xp_for_next_level() -> int:
	return 100 + level * 45

func awaken_pathway(new_pathway: String) -> bool:
	if new_pathway == "Unawakened Mortal":
		return false
	if pathway == "Unawakened Mortal":
		pathway = new_pathway
		sequence_rank = 9
	elif sequence_rank > 0:
		sequence_rank -= 1
	recompute_derived_pools()
	pathway_awakened.emit(pathway, sequence_rank)
	stats_changed.emit()
	return true

func get_melee_damage_multiplier() -> float:
	return 1.0 + float(stats["Strength"]) * 0.015

func get_arcane_damage_multiplier() -> float:
	return 1.0 + float(stats["Codesses"]) * 0.018

func recompute_derived_pools() -> void:
	max_hp = maxf(MIN_MAX_HP, BASE_MAX_HP + float(level - 1) * HP_PER_LEVEL + float(stats["Strength"] - 10) * HP_PER_STRENGTH + float(stats["Stamina"] - 10) * HP_PER_STAMINA + race_hp_bonus + armor_hp_bonus + skill_hp_bonus + breakthrough_hp_bonus)
	max_stamina = maxf(60.0, 100.0 + float(stats["Stamina"] - 10) * 1.8)
	max_spirituality = maxf(40.0, 80.0 + float(stats["Codesses"] - 10) * 2.2 + float(10 - sequence_rank) * 25.0 + race_spirit_bonus + skill_spirit_bonus + alchemy_spirit_bonus + breakthrough_spirit_bonus)
	hp = minf(hp, max_hp)
	stamina = minf(stamina, max_stamina)
	spirituality = minf(spirituality, max_spirituality)

func _recompute_derived_pools() -> void:
	recompute_derived_pools()

func to_save_dict() -> Dictionary:
	return {
		"name": character_name,
		"culture": culture,
		"attire": starter_attire,
		"race": race_name,
		"pathway": pathway,
		"sequence": sequence_rank,
		"work": line_of_work,
		"level": level,
		"xp": xp,
		"unspent": unspent_stat_points,
		"gold": gold_pounds,
		"gems": race_gems,
		"stats": stats.duplicate(),
		"alchemy_spirit": alchemy_spirit_bonus,
		"breakthrough_hp": breakthrough_hp_bonus,
		"breakthrough_spirit": breakthrough_spirit_bonus,
		"hp": hp,
		"stamina": stamina,
		"spirit": spirituality
	}

func from_save_dict(d: Dictionary) -> void:
	character_name = String(d.get("name", character_name))
	culture = String(d.get("culture", culture))
	starter_attire = String(d.get("attire", starter_attire))
	race_name = String(d.get("race", race_name))
	pathway = String(d.get("pathway", pathway))
	sequence_rank = int(d.get("sequence", d.get("sequence_rank", sequence_rank)))
	line_of_work = String(d.get("work", d.get("line_of_work", line_of_work)))
	level = clampi(int(d.get("level", 1)), 1, MAX_LEVEL)
	xp = maxi(0, int(d.get("xp", 0)))
	unspent_stat_points = maxi(0, int(d.get("unspent", d.get("unspent_stat_points", 0))))
	gold_pounds = maxi(0, int(d.get("gold", d.get("gold_pounds", 0))))
	race_gems = maxi(0, int(d.get("gems", 0)))
	alchemy_spirit_bonus = maxf(0.0, float(d.get("alchemy_spirit", 0.0)))
	breakthrough_hp_bonus = maxf(0.0, float(d.get("breakthrough_hp", 0.0)))
	breakthrough_spirit_bonus = maxf(0.0, float(d.get("breakthrough_spirit", 0.0)))
	var st_raw = d.get("stats", {})
	if st_raw is Dictionary:
		var st := st_raw as Dictionary
		for k in stats.keys():
			if st.has(k):
				stats[k] = clampi(int(st[k]), 1, MAX_STAT_PERFECTION)
	sync_race_bonuses(race_name)
	hp = clampf(float(d.get("hp", max_hp)), 1.0, max_hp)
	stamina = clampf(float(d.get("stamina", max_stamina)), 0.0, max_stamina)
	spirituality = clampf(float(d.get("spirit", max_spirituality)), 0.0, max_spirituality)
	stats_changed.emit()
