class_name GuildSystem
extends Node

## Taros Adventurers' & Ascendants' Guild System.
##
## Anchored in Dawnlight Town's walk-through Taros Guildhall
## (npc_guildmaster_voss & npc_guild_receptionist).
##
## Features:
##   - Guild Ranks: F -> E -> D -> C -> B -> A -> S via Guild Points (gp),
##     unlocking shop discount tiers, high-rank bounties, and Guild Crest titles.
##   - Curated & Repeatable Town-to-Wilderness Bounty Board covering Monster
##     Hunts, Thermal Engineering Commissions, Water-Canal/Aqueduct Construction,
##     Exploration, and Boss Bounties.
##   - Full accept_bounty(), record_progress(), claim_reward(), and save/load
##     serialization (to_dict() / from_dict()).

signal guild_registered(adventurer_name: String, rank_code: String)
signal rank_promoted(old_rank: String, new_rank: String, crest_title: String, discount: float)
signal bounty_accepted(bounty_id: String, title: String)
signal bounty_progress_updated(bounty_id: String, progress: int, target: int, ready_to_claim: bool)
signal bounty_reward_claimed(bounty_id: String, gp_awarded: int, gold_awarded: int, items: Array)

const GUILDMASTER_NPC_ID: String = "npc_guildmaster_voss"
const RECEPTIONIST_NPC_ID: String = "npc_guild_receptionist"

const RANK_ORDER: Array[String] = ["F", "E", "D", "C", "B", "A", "S"]

const RANK_TABLE: Dictionary = {
	"F": {"index": 0, "min_gp": 0, "discount": 0.00, "crest_title": "F-Rank Initiate"},
	"E": {"index": 1, "min_gp": 100, "discount": 0.05, "crest_title": "E-Rank Wayfarer"},
	"D": {"index": 2, "min_gp": 300, "discount": 0.10, "crest_title": "D-Rank Warden"},
	"C": {"index": 3, "min_gp": 650, "discount": 0.15, "crest_title": "C-Rank Vanguard"},
	"B": {"index": 4, "min_gp": 1200, "discount": 0.20, "crest_title": "B-Rank Sentinel"},
	"A": {"index": 5, "min_gp": 2200, "discount": 0.25, "crest_title": "A-Rank Paragon"},
	"S": {"index": 6, "min_gp": 4000, "discount": 0.30, "crest_title": "S-Rank Ascendant"},
}

var registered: bool = false
var adventurer_name: String = "Initiate"
var guild_points: int = 0
var current_rank: String = "F"
var total_gold_earned: int = 0
var total_bounties_completed: int = 0

## Catalog of all guild bounties keyed by bounty_id
var _bounty_catalog: Dictionary = {}
## Active accepted bounties keyed by bounty_id -> { "progress": int, "target": int, "completed": bool }
var _active_bounties: Dictionary = {}
## Completed bounty IDs (for one-time completion tracking & history)
var _completed_bounties: Dictionary = {}


func _init() -> void:
	_populate_default_bounties()


func _populate_default_bounties() -> void:
	_bounty_catalog.clear()
	var defs: Array[Dictionary] = [
		{
			"id": "bounty_dawnlight_aqueduct",
			"title": "Dawnlight Canal & Infinite Fountain",
			"category": "water_aqueduct",
			"min_rank": "F",
			"objective_key": "water_source_placed",
			"target": 2,
			"gp_reward": 60,
			"gold_reward": 120,
			"item_rewards": ["water_bucket"],
			"repeatable": false,
			"giver_npc": RECEPTIONIST_NPC_ID,
			"summary": "Restore Dawnlight Town's flowing aqueduct and prime a 2x2 infinite fountain basin.",
		},
		{
			"id": "bounty_whisperwoods_hunt",
			"title": "Emerald Whisperwoods Dire-Wolf Cull",
			"category": "monster_hunt",
			"min_rank": "F",
			"objective_key": "wolf_defeated",
			"target": 5,
			"gp_reward": 75,
			"gold_reward": 150,
			"item_rewards": ["wolf_pelt"],
			"repeatable": true,
			"giver_npc": RECEPTIONIST_NPC_ID,
			"summary": "Clear aggressive dire-wolves prowling beyond the Dawnlight Stone Gatehouse.",
		},
		{
			"id": "bounty_steam_dynamo_commission",
			"title": "Ironspire Steam Dynamo Calibration",
			"category": "thermal_engineering",
			"min_rank": "E",
			"objective_key": "ore_pulverized",
			"target": 4,
			"gp_reward": 140,
			"gold_reward": 280,
			"item_rewards": ["fluxduct", "iron_dust"],
			"repeatable": true,
			"giver_npc": GUILDMASTER_NPC_ID,
			"summary": "Power a Pulverizer via Arcane Fluxducts and deliver doubled ore dust to the Guildhall.",
		},
		{
			"id": "bounty_hydro_turbine_survey",
			"title": "Harbor of Dawn Hydro-Kinetic Survey",
			"category": "water_aqueduct",
			"min_rank": "E",
			"objective_key": "hydro_dynamo_powered",
			"target": 1,
			"gp_reward": 130,
			"gold_reward": 260,
			"item_rewards": ["hydro_kinetic_dynamo"],
			"repeatable": false,
			"giver_npc": RECEPTIONIST_NPC_ID,
			"summary": "Spin a Hydro-Kinetic Dynamo directly from a live flowing water channel.",
		},
		{
			"id": "bounty_frostpeak_thermal_outpost",
			"title": "Frostpeak Tundra Thermal Outpost",
			"category": "exploration",
			"min_rank": "D",
			"objective_key": "frostpeak_shelter_warmed",
			"target": 1,
			"gp_reward": 220,
			"gold_reward": 450,
			"item_rewards": ["arcane_air_conditioner"],
			"repeatable": false,
			"giver_npc": GUILDMASTER_NPC_ID,
			"summary": "Establish a heated shelter in Frostpeak Tundra (-12C) with active thermal regulation.",
		},
		{
			"id": "bounty_sunscorch_cryo_relief",
			"title": "Sunscorch Desert Cryo-Relief",
			"category": "thermal_engineering",
			"min_rank": "C",
			"objective_key": "ice_block_produced",
			"target": 6,
			"gp_reward": 350,
			"gold_reward": 720,
			"item_rewards": ["glacial_precipitator"],
			"repeatable": true,
			"giver_npc": RECEPTIONIST_NPC_ID,
			"summary": "Operate a Glacial Precipitator to supply ice blocks and cooling to Sunscorch caravans.",
		},
		{
			"id": "bounty_cave_stalker_purge",
			"title": "Natural Caves Stalker Purge",
			"category": "monster_hunt",
			"min_rank": "B",
			"objective_key": "cave_stalker_defeated",
			"target": 8,
			"gp_reward": 550,
			"gold_reward": 1100,
			"item_rewards": ["thermal_energy_cell"],
			"repeatable": true,
			"giver_npc": GUILDMASTER_NPC_ID,
			"summary": "Eliminate deep-cavern stalkers threatening Ironspire ore veins.",
		},
		{
			"id": "bounty_ashlands_magmatic_core",
			"title": "Obsidian Ashlands Magmatic Core Tap",
			"category": "exploration",
			"min_rank": "A",
			"objective_key": "magmatic_dynamo_active",
			"target": 1,
			"gp_reward": 950,
			"gold_reward": 1900,
			"item_rewards": ["magmatic_core_shard"],
			"repeatable": false,
			"giver_npc": GUILDMASTER_NPC_ID,
			"summary": "Survive the 52C Obsidian Ashlands and bring a Magmatic Dynamo online.",
		},
		{
			"id": "bounty_sovereign_of_cinders",
			"title": "Boss Bounty: Sovereign of Cinders",
			"category": "boss_bounty",
			"min_rank": "S",
			"objective_key": "boss_cinder_sovereign_defeated",
			"target": 1,
			"gp_reward": 1800,
			"gold_reward": 5000,
			"item_rewards": ["ascendant_guild_crest"],
			"repeatable": true,
			"giver_npc": GUILDMASTER_NPC_ID,
			"summary": "Vanquish the Sovereign of Cinders lurking at the rim of the Obsidian Ashlands.",
		},
	]
	for d in defs:
		_bounty_catalog[String(d["id"])] = d


# ---------------------------------------------------------------------------
# Registration & Rank Progression
# ---------------------------------------------------------------------------

func register_member(p_name: String = "Initiate") -> Dictionary:
	adventurer_name = p_name.strip_edges() if not p_name.strip_edges().is_empty() else "Initiate"
	registered = true
	_recompute_rank(false)
	guild_registered.emit(adventurer_name, current_rank)
	return get_rank_info()


func get_rank() -> String:
	return current_rank


func get_rank_index(rank_code: String = "") -> int:
	var code: String = current_rank if rank_code.is_empty() else rank_code
	var info: Dictionary = RANK_TABLE.get(code, RANK_TABLE["F"])
	return int(info.get("index", 0))


func get_guild_points() -> int:
	return guild_points


func get_shop_discount() -> float:
	var info: Dictionary = RANK_TABLE.get(current_rank, RANK_TABLE["F"])
	return float(info.get("discount", 0.0))


func get_crest_title() -> String:
	var info: Dictionary = RANK_TABLE.get(current_rank, RANK_TABLE["F"])
	return String(info.get("crest_title", "F-Rank Initiate"))


func get_rank_info(rank_code: String = "") -> Dictionary:
	var code: String = current_rank if rank_code.is_empty() else rank_code
	var info: Dictionary = RANK_TABLE.get(code, RANK_TABLE["F"])
	var idx: int = int(info.get("index", 0))
	var next_rank: String = RANK_ORDER[idx + 1] if idx + 1 < RANK_ORDER.size() else ""
	var next_gp: int = int((RANK_TABLE[next_rank] as Dictionary)["min_gp"]) if not next_rank.is_empty() else int(info["min_gp"])
	return {
		"rank": code,
		"index": idx,
		"min_gp": int(info["min_gp"]),
		"guild_points": guild_points,
		"next_rank": next_rank,
		"next_rank_gp": next_gp,
		"discount": float(info["discount"]),
		"crest_title": String(info["crest_title"]),
	}


func add_guild_points(amount: int) -> Dictionary:
	if amount <= 0:
		return {"promoted": false, "rank": current_rank, "guild_points": guild_points}
	var old_rank: String = current_rank
	guild_points += amount
	var promoted: bool = _recompute_rank(true)
	return {
		"promoted": promoted,
		"old_rank": old_rank,
		"rank": current_rank,
		"guild_points": guild_points,
		"crest_title": get_crest_title(),
		"discount": get_shop_discount(),
	}


func _recompute_rank(emit_signal_on_change: bool) -> bool:
	var best_rank: String = "F"
	for code in RANK_ORDER:
		var req: int = int((RANK_TABLE[code] as Dictionary)["min_gp"])
		if guild_points >= req:
			best_rank = code
	if best_rank != current_rank:
		var old_rank: String = current_rank
		current_rank = best_rank
		if emit_signal_on_change:
			rank_promoted.emit(old_rank, current_rank, get_crest_title(), get_shop_discount())
		return true
	return false


# ---------------------------------------------------------------------------
# Bounty Board Operations
# ---------------------------------------------------------------------------

func get_bounty_definition(bounty_id: String) -> Dictionary:
	if not _bounty_catalog.has(bounty_id):
		return {}
	return (_bounty_catalog[bounty_id] as Dictionary).duplicate(true)


func get_available_bounties(include_locked: bool = false) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var my_idx: int = get_rank_index()
	for bid_var in _bounty_catalog.keys():
		var bid: String = String(bid_var)
		var def: Dictionary = _bounty_catalog[bid]
		var req_idx: int = get_rank_index(String(def.get("min_rank", "F")))
		var locked: bool = my_idx < req_idx
		if locked and not include_locked:
			continue
		if not bool(def.get("repeatable", false)) and _completed_bounties.has(bid):
			continue
		if _active_bounties.has(bid):
			continue
		var entry: Dictionary = def.duplicate(true)
		entry["locked"] = locked
		out.append(entry)
	return out


func accept_bounty(bounty_id: String) -> Dictionary:
	if not _bounty_catalog.has(bounty_id):
		return {"ok": false, "reason": "unknown_bounty"}
	var def: Dictionary = _bounty_catalog[bounty_id]
	if get_rank_index() < get_rank_index(String(def.get("min_rank", "F"))):
		return {"ok": false, "reason": "rank_too_low", "required_rank": String(def.get("min_rank", "F"))}
	if _active_bounties.has(bounty_id):
		return {"ok": false, "reason": "already_active"}
	if not bool(def.get("repeatable", false)) and _completed_bounties.has(bounty_id):
		return {"ok": false, "reason": "already_completed"}

	var target: int = maxi(1, int(def.get("target", 1)))
	_active_bounties[bounty_id] = {
		"id": bounty_id,
		"progress": 0,
		"target": target,
		"ready_to_claim": false,
	}
	bounty_accepted.emit(bounty_id, String(def.get("title", bounty_id)))
	return {"ok": true, "bounty_id": bounty_id, "target": target}


func record_progress(bounty_id: String, delta: int = 1) -> Dictionary:
	if not _active_bounties.has(bounty_id) or delta <= 0:
		return {"ok": false, "reason": "not_active"}
	var state: Dictionary = _active_bounties[bounty_id]
	var target: int = int(state.get("target", 1))
	var new_prog: int = mini(target, int(state.get("progress", 0)) + delta)
	var ready: bool = new_prog >= target
	state["progress"] = new_prog
	state["ready_to_claim"] = ready
	_active_bounties[bounty_id] = state
	bounty_progress_updated.emit(bounty_id, new_prog, target, ready)
	return {
		"ok": true,
		"bounty_id": bounty_id,
		"progress": new_prog,
		"target": target,
		"ready_to_claim": ready,
	}


func record_event_progress(objective_key: String, delta: int = 1) -> Array[String]:
	var updated: Array[String] = []
	for bid_var in _active_bounties.keys():
		var bid: String = String(bid_var)
		var def: Dictionary = _bounty_catalog.get(bid, {})
		if String(def.get("objective_key", "")) == objective_key:
			var res: Dictionary = record_progress(bid, delta)
			if bool(res.get("ok", false)):
				updated.append(bid)
	return updated


func claim_reward(bounty_id: String) -> Dictionary:
	if not _active_bounties.has(bounty_id):
		return {"ok": false, "reason": "not_active"}
	var state: Dictionary = _active_bounties[bounty_id]
	if not bool(state.get("ready_to_claim", false)):
		return {
			"ok": false,
			"reason": "incomplete",
			"progress": int(state.get("progress", 0)),
			"target": int(state.get("target", 1)),
		}
	var def: Dictionary = _bounty_catalog[bounty_id]
	_active_bounties.erase(bounty_id)
	_completed_bounties[bounty_id] = int(_completed_bounties.get(bounty_id, 0)) + 1
	total_bounties_completed += 1

	var gp_award: int = int(def.get("gp_reward", 50))
	var gold_award: int = int(def.get("gold_reward", 100))
	var items_award: Array = (def.get("item_rewards", []) as Array).duplicate()
	total_gold_earned += gold_award

	var rank_res: Dictionary = add_guild_points(gp_award)
	bounty_reward_claimed.emit(bounty_id, gp_award, gold_award, items_award)

	return {
		"ok": true,
		"bounty_id": bounty_id,
		"gp_awarded": gp_award,
		"gold_awarded": gold_award,
		"items": items_award,
		"promoted": bool(rank_res.get("promoted", false)),
		"new_rank": current_rank,
		"guild_points": guild_points,
	}


func get_active_bounties() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for bid_var in _active_bounties.keys():
		var bid: String = String(bid_var)
		var state: Dictionary = _active_bounties[bid]
		var def: Dictionary = _bounty_catalog.get(bid, {})
		out.append({
			"id": bid,
			"title": String(def.get("title", bid)),
			"category": String(def.get("category", "")),
			"progress": int(state.get("progress", 0)),
			"target": int(state.get("target", 1)),
			"ready_to_claim": bool(state.get("ready_to_claim", false)),
		})
	return out


func get_completed_bounty_ids() -> Array[String]:
	var out: Array[String] = []
	for bid_var in _completed_bounties.keys():
		out.append(String(bid_var))
	out.sort()
	return out


func get_npc_briefing(npc_id: String) -> String:
	if npc_id == GUILDMASTER_NPC_ID:
		return "Guildmaster Voss (%s): Welcome to the Taros Guildhall in Dawnlight Town. Earn Guild Points through bounties to rise from F-Rank to S-Rank Ascendant." % get_crest_title()
	if npc_id == RECEPTIONIST_NPC_ID:
		return "Guild Receptionist: Current standing %s (%d GP, %d%% guild discount). %d bounties are posted on the board." % [
			get_crest_title(),
			guild_points,
			int(round(get_shop_discount() * 100.0)),
			get_available_bounties().size(),
		]
	return "Taros Adventurers' & Ascendants' Guild — Rank %s (%d GP)." % [current_rank, guild_points]


# ---------------------------------------------------------------------------
# Serialization
# ---------------------------------------------------------------------------

func to_save_dict() -> Dictionary:
	return to_dict()

func from_save_dict(data: Dictionary) -> void:
	from_dict(data)

func reset_for_new_game() -> void:
	registered = false
	adventurer_name = "Initiate"
	guild_points = 0
	current_rank = "F"
	total_gold_earned = 0
	total_bounties_completed = 0
	_active_bounties.clear()
	_completed_bounties.clear()

func to_dict() -> Dictionary:
	return {
		"registered": registered,
		"adventurer_name": adventurer_name,
		"guild_points": guild_points,
		"current_rank": current_rank,
		"total_gold_earned": total_gold_earned,
		"total_bounties_completed": total_bounties_completed,
		"active_bounties": _active_bounties.duplicate(true),
		"completed_bounties": _completed_bounties.duplicate(true),
	}


func from_dict(data: Dictionary) -> void:
	registered = bool(data.get("registered", false))
	adventurer_name = String(data.get("adventurer_name", "Initiate"))
	guild_points = maxi(0, int(data.get("guild_points", 0)))
	total_gold_earned = maxi(0, int(data.get("total_gold_earned", 0)))
	total_bounties_completed = maxi(0, int(data.get("total_bounties_completed", 0)))

	_active_bounties.clear()
	var act_var: Variant = data.get("active_bounties", {})
	if act_var is Dictionary:
		for k in (act_var as Dictionary).keys():
			var bid: String = String(k)
			if _bounty_catalog.has(bid) and (act_var as Dictionary)[k] is Dictionary:
				_active_bounties[bid] = ((act_var as Dictionary)[k] as Dictionary).duplicate(true)

	_completed_bounties.clear()
	var comp_var: Variant = data.get("completed_bounties", {})
	if comp_var is Dictionary:
		for k in (comp_var as Dictionary).keys():
			_completed_bounties[String(k)] = int((comp_var as Dictionary)[k])

	_recompute_rank(false)
