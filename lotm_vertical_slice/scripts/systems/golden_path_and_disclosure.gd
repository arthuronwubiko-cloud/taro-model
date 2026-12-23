class_name GoldenPathAndDisclosureSystem
extends Node

## Phase 3: First-15-Minute Golden Path Director & Progressive Disclosure.
## Keeps the opening clutter-free by unlocking late-game systems naturally as
## the player hits key early milestones (Creative Mode bypasses all gates).

signal stage_advanced(stage_index: int, stage_id: String, title: String, hint: String, unlocked_features: Array[String])
signal feature_unlocked(feature_id: String)

enum Stage {
	AWAKENING = 0,
	FIRST_COMBAT = 1,
	PARRY_AND_POSTURE = 2,
	PATHWAY_AWAKENING = 3,
	TRIAL_MINIBOSS = 4,
	OPEN_WORLD = 5,
}

const STAGE_DEFS: Array[Dictionary] = [
	{
		"id": "awaken_shrine",
		"title": "Awaken at Dawnlight Shrine",
		"hint": "Move around, equip your starter weapon, and step toward the Proving Grounds.",
		"unlocks": ["movement", "basic_hud", "interact"],
	},
	{
		"id": "first_combat",
		"title": "First Clash",
		"hint": "Land a 3-hit melee combo or dodge-roll an enemy strike.",
		"unlocks": ["combat_hud", "dodge", "target_lock"],
	},
	{
		"id": "parry_and_posture",
		"title": "Break Their Balance",
		"hint": "Time a Parry or heavy combo to break an enemy's Posture and land a Riposte.",
		"unlocks": ["parry_hud", "inventory", "crafting_basic"],
	},
	{
		"id": "pathway_awakening",
		"title": "Awaken Your Pathway",
		"hint": "Attune your first Arcane Pathway to unlock your signature traversal & combat power.",
		"unlocks": ["pathway_skills", "skill_tree", "quests_journal"],
	},
	{
		"id": "trial_miniboss",
		"title": "Trial of the Proving Grounds",
		"hint": "Defeat the Trial Guardian to open the gates of Dawnlight Town.",
		"unlocks": ["map_waygates", "villager_trades", "guild_bounties"],
	},
	{
		"id": "open_world",
		"title": "The Day Has Come",
		"hint": "All of Taros is open: explore biomes, master forging, kinetics, boats, and ascension.",
		"unlocks": ["smeltery", "create_kinetics", "meditation", "boats", "taming", "creative_menu"],
	},
]

var current_stage: int = Stage.AWAKENING
var progressive_disclosure_enabled: bool = true
var creative_bypass: bool = false
var _unlocked: Dictionary = {}
var _bus_bound: bool = false


func _init() -> void:
	_apply_unlocks_up_to(Stage.AWAKENING)


func bind_event_bus() -> void:
	if _bus_bound:
		return
	_bus_bound = true
	var bus := TarosEventBus.get_bus()
	bus.player_perfect_parry.connect(func(_attacker: Node3D, _pos: Vector3):
		if current_stage == Stage.PARRY_AND_POSTURE:
			advance_to_stage(Stage.PATHWAY_AWAKENING)
	)
	bus.enemy_posture_broken.connect(func(_enemy: Node3D, _sp: String, _pos: Vector3):
		if current_stage == Stage.PARRY_AND_POSTURE:
			advance_to_stage(Stage.PATHWAY_AWAKENING)
	)


func _apply_unlocks_up_to(stage_idx: int) -> Array[String]:
	var newly_unlocked: Array[String] = []
	var clamped: int = clampi(stage_idx, 0, STAGE_DEFS.size() - 1)
	for i in range(clamped + 1):
		var def: Dictionary = STAGE_DEFS[i]
		var feats: Array = def.get("unlocks", []) as Array
		for f in feats:
			var fid: String = String(f)
			if not _unlocked.has(fid):
				_unlocked[fid] = true
				newly_unlocked.append(fid)
				feature_unlocked.emit(fid)
	return newly_unlocked


func is_feature_unlocked(feature_id: String) -> bool:
	if not progressive_disclosure_enabled or creative_bypass:
		return true
	if current_stage >= Stage.OPEN_WORLD:
		return true
	return _unlocked.has(feature_id)


func get_current_stage_info() -> Dictionary:
	var idx: int = clampi(current_stage, 0, STAGE_DEFS.size() - 1)
	var def: Dictionary = STAGE_DEFS[idx]
	return {
		"stage_index": idx,
		"id": String(def.get("id", "")),
		"title": String(def.get("title", "")),
		"hint": String(def.get("hint", "")),
		"progress_ratio": float(idx) / float(maxi(1, STAGE_DEFS.size() - 1)),
	}


func advance_to_stage(target_stage: int) -> bool:
	var clamped: int = clampi(target_stage, 0, STAGE_DEFS.size() - 1)
	if clamped <= current_stage:
		return false
	current_stage = clamped
	var newly_unlocked: Array[String] = _apply_unlocks_up_to(current_stage)
	var def: Dictionary = STAGE_DEFS[current_stage]
	stage_advanced.emit(
		current_stage,
		String(def.get("id", "")),
		String(def.get("title", "")),
		String(def.get("hint", "")),
		newly_unlocked
	)
	return true


func record_milestone(milestone_id: String) -> bool:
	match milestone_id:
		"first_hit", "first_dodge":
			if current_stage == Stage.AWAKENING:
				return advance_to_stage(Stage.FIRST_COMBAT)
			if current_stage == Stage.FIRST_COMBAT:
				return advance_to_stage(Stage.PARRY_AND_POSTURE)
		"parry_or_posture_break":
			if current_stage <= Stage.PARRY_AND_POSTURE:
				return advance_to_stage(Stage.PATHWAY_AWAKENING)
		"pathway_awakened":
			if current_stage <= Stage.PATHWAY_AWAKENING:
				return advance_to_stage(Stage.TRIAL_MINIBOSS)
		"miniboss_defeated":
			if current_stage <= Stage.TRIAL_MINIBOSS:
				return advance_to_stage(Stage.OPEN_WORLD)
	return false


func unlock_all_features() -> void:
	advance_to_stage(Stage.OPEN_WORLD)


func to_dict() -> Dictionary:
	return {
		"current_stage": current_stage,
		"progressive_disclosure_enabled": progressive_disclosure_enabled,
	}


func from_dict(data: Dictionary) -> void:
	if data.is_empty():
		return
	progressive_disclosure_enabled = bool(data.get("progressive_disclosure_enabled", true))
	var saved_stage: int = clampi(int(data.get("current_stage", Stage.AWAKENING)), 0, STAGE_DEFS.size() - 1)
	current_stage = saved_stage
	_unlocked.clear()
	_apply_unlocks_up_to(current_stage)
