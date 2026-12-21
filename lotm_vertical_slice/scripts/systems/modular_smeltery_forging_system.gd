class_name ModularSmelteryForgingSystem
extends Node

## Modular Molten Smeltery, Part-by-Part Weapon/Tool Forging & Class Mastery Tier System.
##
## Features:
##   1. Multi-Block Molten Smeltery:
##      - Fuel tank accepting lava (1350C), taros_oil (1450C), or coal (1150C).
##      - Melts raw ores (288 mB = 2x yield) & ingots (144 mB) into live molten fluid tanks.
##      - Live molten alloying (arcane_bronze, obsidian_steel, astral_electrum, sovereign_taros_alloy)
##        with Alchemist +25% bonus alloy yield.
##   2. Modular Part Casting & Assembly:
##      - Reusable Gold/Brass Part Casts across heads/blades, connectors/bindings, and handles/shafts.
##      - 9 modular weapon/tool blueprints (sword, greatsword, spear, battleaxe, warhammer,
##        bow, staff, pickaxe, claws).
##      - Material stat curves + 8 special traits (Searing, Shatterproof, Astral Leech,
##        Lightweight, Frostbite, Magnetic, Dense, Soulbound).
##      - 3-5 upgrade modifier slots (haste_dust, quartz_edge, obsidian_plate,
##        fortune_amber, mystic_infusion).
##   3. Class / Starting Job Mastery Tier-Roll System:
##      - 6 quality tiers (Common 1.00x -> Mythic 1.65x).
##      - Every Starting Job (Blacksmith, Mason, Carpenter/Shipwright, Enchanter/Arcanist,
##        Alchemist, Tailor) grants a +0.35 to +0.55 tier-roll shift and rising minimum tier
##        floor on its signature craft families.

signal smeltery_fueled(fuel_type: String, smeltery_temp_c: float, fuel_mb: float)
signal material_melted(material_id: String, added_mb: int, total_mb: int)
signal alloy_mixed(alloy_id: String, produced_mb: int, crafter_job: String)
signal part_cast(part_type: String, material_id: String, cost_mb: int)
signal weapon_assembled(weapon_id: String, weapon_type: String, tier_name: String, crafter_job: String)
signal modifier_applied(weapon_id: String, mod_id: String, slots_used: int, slots_max: int)

const INGOT_MB: int = 144
const ORE_MB: int = 288
const NUGGET_MB: int = 16
const ALLOY_BATCH_MB: int = 36
const MAX_TANK_CAPACITY_MB: int = 24000
const MAX_FUEL_MB: float = 4000.0
const AMBIENT_TEMP_C: float = 22.0
const MAX_SMELTERY_TEMP_C: float = 1450.0

const SMELTERY_FUELS: Dictionary = {
	"coal": {
		"id": "coal",
		"name": "Coal Coke",
		"burn_temp_c": 1150.0,
		"fuel_mb_per_unit": 250.0,
		"melt_cost_mb": 25.0,
	},
	"lava": {
		"id": "lava",
		"name": "Molten Lava",
		"burn_temp_c": 1350.0,
		"fuel_mb_per_unit": 1000.0,
		"melt_cost_mb": 20.0,
	},
	"taros_oil": {
		"id": "taros_oil",
		"name": "Taros Oil",
		"burn_temp_c": 1450.0,
		"fuel_mb_per_unit": 1000.0,
		"melt_cost_mb": 16.0,
	},
}

## Quality tiers from Common (1.00x) to Mythic (1.65x).
const QUALITY_TIERS: Array[Dictionary] = [
	{"tier": 0, "id": "common", "name": "Common", "multiplier": 1.00, "threshold": 0.00, "bonus_mod_slots": 0, "color": "#EAE0CC"},
	{"tier": 1, "id": "uncommon", "name": "Uncommon", "multiplier": 1.12, "threshold": 0.42, "bonus_mod_slots": 0, "color": "#5CD68D"},
	{"tier": 2, "id": "rare", "name": "Rare", "multiplier": 1.25, "threshold": 0.72, "bonus_mod_slots": 0, "color": "#56C8E8"},
	{"tier": 3, "id": "epic", "name": "Epic", "multiplier": 1.40, "threshold": 0.95, "bonus_mod_slots": 1, "color": "#B975FF"},
	{"tier": 4, "id": "legendary", "name": "Legendary", "multiplier": 1.52, "threshold": 1.16, "bonus_mod_slots": 1, "color": "#F5B841"},
	{"tier": 5, "id": "mythic", "name": "Mythic", "multiplier": 1.65, "threshold": 1.36, "bonus_mod_slots": 2, "color": "#FF6B8A"},
]

## Raw ores, smelted alloys, and crafting handle materials with stat curves & traits.
const MATERIALS: Dictionary = {
	"iron": {
		"id": "iron", "name": "Iron", "meltable": true, "melt_temp_c": 800.0,
		"base_damage": 14.0, "attack_speed": 1.05, "durability": 260, "handle_multiplier": 1.00,
		"mining_tier": 2, "elemental_power": 4.0, "trait": "Magnetic",
	},
	"copper": {
		"id": "copper", "name": "Copper", "meltable": true, "melt_temp_c": 700.0,
		"base_damage": 11.0, "attack_speed": 1.12, "durability": 190, "handle_multiplier": 0.95,
		"mining_tier": 1, "elemental_power": 8.0, "trait": "Magnetic",
	},
	"tin": {
		"id": "tin", "name": "Tin", "meltable": true, "melt_temp_c": 550.0,
		"base_damage": 9.0, "attack_speed": 1.22, "durability": 150, "handle_multiplier": 0.92,
		"mining_tier": 1, "elemental_power": 5.0, "trait": "Lightweight",
	},
	"silver": {
		"id": "silver", "name": "Silver", "meltable": true, "melt_temp_c": 820.0,
		"base_damage": 15.0, "attack_speed": 1.18, "durability": 220, "handle_multiplier": 1.02,
		"mining_tier": 2, "elemental_power": 16.0, "trait": "Frostbite",
	},
	"gold": {
		"id": "gold", "name": "Gold", "meltable": true, "melt_temp_c": 850.0,
		"base_damage": 12.0, "attack_speed": 1.25, "durability": 140, "handle_multiplier": 0.90,
		"mining_tier": 1, "elemental_power": 22.0, "trait": "Dense",
	},
	"obsidian": {
		"id": "obsidian", "name": "Obsidian", "meltable": true, "melt_temp_c": 1100.0,
		"base_damage": 21.0, "attack_speed": 0.88, "durability": 480, "handle_multiplier": 1.18,
		"mining_tier": 4, "elemental_power": 10.0, "trait": "Shatterproof",
	},
	"astral_steel": {
		"id": "astral_steel", "name": "Astral Steel", "meltable": true, "melt_temp_c": 1150.0,
		"base_damage": 24.0, "attack_speed": 1.15, "durability": 420, "handle_multiplier": 1.20,
		"mining_tier": 4, "elemental_power": 26.0, "trait": "Astral Leech",
	},
	"mithril": {
		"id": "mithril", "name": "Mithril", "meltable": true, "melt_temp_c": 1200.0,
		"base_damage": 26.0, "attack_speed": 1.32, "durability": 520, "handle_multiplier": 1.28,
		"mining_tier": 5, "elemental_power": 24.0, "trait": "Lightweight",
	},
	"dragonbone": {
		"id": "dragonbone", "name": "Dragonbone", "meltable": true, "melt_temp_c": 1250.0,
		"base_damage": 31.0, "attack_speed": 1.08, "durability": 640, "handle_multiplier": 1.35,
		"mining_tier": 5, "elemental_power": 28.0, "trait": "Searing",
	},
	"soul_amber": {
		"id": "soul_amber", "name": "Soul Amber", "meltable": true, "melt_temp_c": 1050.0,
		"base_damage": 22.0, "attack_speed": 1.14, "durability": 390, "handle_multiplier": 1.22,
		"mining_tier": 3, "elemental_power": 36.0, "trait": "Soulbound",
	},
	# Smelted Alloys
	"arcane_bronze": {
		"id": "arcane_bronze", "name": "Arcane Bronze", "meltable": true, "is_alloy": true, "melt_temp_c": 900.0,
		"base_damage": 19.0, "attack_speed": 1.14, "durability": 360, "handle_multiplier": 1.15,
		"mining_tier": 3, "elemental_power": 18.0, "trait": "Dense",
	},
	"obsidian_steel": {
		"id": "obsidian_steel", "name": "Obsidian Steel", "meltable": true, "is_alloy": true, "melt_temp_c": 1180.0,
		"base_damage": 29.0, "attack_speed": 0.98, "durability": 720, "handle_multiplier": 1.32,
		"mining_tier": 5, "elemental_power": 16.0, "trait": "Shatterproof",
	},
	"astral_electrum": {
		"id": "astral_electrum", "name": "Astral Electrum", "meltable": true, "is_alloy": true, "melt_temp_c": 1220.0,
		"base_damage": 28.0, "attack_speed": 1.26, "durability": 560, "handle_multiplier": 1.26,
		"mining_tier": 5, "elemental_power": 42.0, "trait": "Astral Leech",
	},
	"sovereign_taros_alloy": {
		"id": "sovereign_taros_alloy", "name": "Sovereign Taros Alloy", "meltable": true, "is_alloy": true, "melt_temp_c": 1380.0,
		"base_damage": 42.0, "attack_speed": 1.20, "durability": 1100, "handle_multiplier": 1.50,
		"mining_tier": 6, "elemental_power": 52.0, "trait": "Soulbound", "secondary_trait": "Searing",
	},
	# Non-metallic handle / string / grip materials
	"hardwood": {
		"id": "hardwood", "name": "Hardwood", "meltable": false, "melt_temp_c": 0.0,
		"base_damage": 8.0, "attack_speed": 1.16, "durability": 180, "handle_multiplier": 1.08,
		"mining_tier": 1, "elemental_power": 6.0, "trait": "Lightweight",
	},
	"woven_silk": {
		"id": "woven_silk", "name": "Woven Silk", "meltable": false, "melt_temp_c": 0.0,
		"base_damage": 10.0, "attack_speed": 1.28, "durability": 220, "handle_multiplier": 1.14,
		"mining_tier": 1, "elemental_power": 14.0, "trait": "Lightweight",
	},
}

## Live molten alloy recipes evaluated in order (base alloys first, then sovereign_taros_alloy).
const ALLOY_RECIPES: Array[Dictionary] = [
	{
		"output": "arcane_bronze",
		"inputs": {"copper": 3, "tin": 1},
		"output_ratio": 4,
		"min_temp_c": 900.0,
	},
	{
		"output": "obsidian_steel",
		"inputs": {"iron": 2, "obsidian": 1},
		"output_ratio": 3,
		"min_temp_c": 1150.0,
	},
	{
		"output": "astral_electrum",
		"inputs": {"gold": 1, "silver": 1, "astral_steel": 1},
		"output_ratio": 3,
		"min_temp_c": 1200.0,
	},
	{
		"output": "sovereign_taros_alloy",
		"inputs": {"obsidian_steel": 2, "dragonbone": 1, "soul_amber": 1},
		"output_ratio": 4,
		"min_temp_c": 1350.0,
	},
]

## Reusable Gold/Brass Part Casts.
const PART_CASTS: Dictionary = {
	# Heads / Blades
	"sword_blade": {"slot": "head", "cost_mb": 288, "damage_scale": 1.05, "speed_scale": 1.05, "durability_scale": 1.00},
	"spear_head": {"slot": "head", "cost_mb": 288, "damage_scale": 1.00, "speed_scale": 1.12, "durability_scale": 0.95},
	"axe_head": {"slot": "head", "cost_mb": 288, "damage_scale": 1.22, "speed_scale": 0.88, "durability_scale": 1.08},
	"hammer_head": {"slot": "head", "cost_mb": 432, "damage_scale": 1.38, "speed_scale": 0.76, "durability_scale": 1.35},
	"bow_limb": {"slot": "head", "cost_mb": 288, "damage_scale": 1.08, "speed_scale": 1.10, "durability_scale": 0.92},
	"staff_focus": {"slot": "head", "cost_mb": 288, "damage_scale": 0.92, "speed_scale": 1.08, "durability_scale": 0.95},
	"pickaxe_head": {"slot": "head", "cost_mb": 288, "damage_scale": 0.85, "speed_scale": 1.00, "durability_scale": 1.25},
	# Connectors / Bindings
	"crossguard": {"slot": "connector", "cost_mb": 144, "durability_bonus": 70, "damage_bonus": 2.5, "elemental_bonus": 2.0},
	"binding": {"slot": "connector", "cost_mb": 144, "durability_bonus": 55, "damage_bonus": 1.5, "elemental_bonus": 3.0},
	"reinforced_plate": {"slot": "connector", "cost_mb": 288, "durability_bonus": 140, "damage_bonus": 4.0, "elemental_bonus": 2.0},
	"runic_conduit": {"slot": "connector", "cost_mb": 144, "durability_bonus": 45, "damage_bonus": 2.0, "elemental_bonus": 16.0},
	# Handles / Shafts
	"grip_handle": {"slot": "handle", "cost_mb": 144, "handle_mult_bonus": 0.05, "speed_bonus": 0.08},
	"long_shaft": {"slot": "handle", "cost_mb": 288, "handle_mult_bonus": 0.12, "speed_bonus": 0.02},
	"tough_rod": {"slot": "handle", "cost_mb": 288, "handle_mult_bonus": 0.22, "speed_bonus": -0.04},
	"bowstring": {"slot": "handle", "cost_mb": 144, "handle_mult_bonus": 0.10, "speed_bonus": 0.14},
}

## Modular Weapon & Tool Blueprints.
const WEAPON_BLUEPRINTS: Dictionary = {
	"sword": {"name": "Modular Sword", "head": "sword_blade", "connector": "crossguard", "handle": "grip_handle", "base_mod_slots": 3, "damage_mult": 1.00, "speed_mult": 1.05},
	"greatsword": {"name": "Modular Greatsword", "head": "sword_blade", "connector": "reinforced_plate", "handle": "tough_rod", "base_mod_slots": 3, "damage_mult": 1.38, "speed_mult": 0.78},
	"spear": {"name": "Modular Spear", "head": "spear_head", "connector": "binding", "handle": "long_shaft", "base_mod_slots": 3, "damage_mult": 1.08, "speed_mult": 1.10},
	"battleaxe": {"name": "Modular Battleaxe", "head": "axe_head", "connector": "reinforced_plate", "handle": "tough_rod", "base_mod_slots": 3, "damage_mult": 1.28, "speed_mult": 0.85},
	"warhammer": {"name": "Modular Warhammer", "head": "hammer_head", "connector": "reinforced_plate", "handle": "tough_rod", "base_mod_slots": 3, "damage_mult": 1.45, "speed_mult": 0.72},
	"bow": {"name": "Modular Longbow", "head": "bow_limb", "connector": "binding", "handle": "bowstring", "base_mod_slots": 3, "damage_mult": 1.12, "speed_mult": 1.08},
	"staff": {"name": "Modular Arcane Staff", "head": "staff_focus", "connector": "runic_conduit", "handle": "long_shaft", "base_mod_slots": 3, "damage_mult": 0.95, "speed_mult": 1.04},
	"pickaxe": {"name": "Modular Pickaxe", "head": "pickaxe_head", "connector": "binding", "handle": "tough_rod", "base_mod_slots": 3, "damage_mult": 0.85, "speed_mult": 1.00},
	"claws": {"name": "Modular Twin Claws", "head": "sword_blade", "connector": "binding", "handle": "grip_handle", "base_mod_slots": 3, "damage_mult": 0.94, "speed_mult": 1.36},
}

## Upgrade / Modifier definitions (applied to assembled weapons/tools).
const MODIFIERS: Dictionary = {
	"haste_dust": {
		"id": "haste_dust", "name": "Haste Dust",
		"stat": "attack_speed", "amount": 0.18, "description": "+0.18 Attack Speed",
	},
	"quartz_edge": {
		"id": "quartz_edge", "name": "Quartz Edge",
		"stat": "damage", "amount": 8.0, "description": "+8.0 Weapon Damage",
	},
	"obsidian_plate": {
		"id": "obsidian_plate", "name": "Obsidian Plate",
		"stat": "durability", "amount": 220.0, "description": "+220 Max Durability",
	},
	"fortune_amber": {
		"id": "fortune_amber", "name": "Fortune Amber",
		"stat": "loot_bonus", "amount": 0.25, "description": "+25% Bonus Loot Yield",
	},
	"mystic_infusion": {
		"id": "mystic_infusion", "name": "Mystic Infusion",
		"stat": "elemental_power", "amount": 18.0, "description": "+18.0 Elemental Power",
	},
}

## Job Mastery Specialty definitions (including catalog aliases shipwright->carpenter, arcanist->enchanter).
const JOB_ALIASES: Dictionary = {
	"shipwright": "carpenter",
	"arcanist": "enchanter",
}

const JOB_SPECIALTIES: Dictionary = {
	"blacksmith": {
		"name": "Blacksmith",
		"base_shift": 0.42,
		"max_shift": 0.55,
		"alloy_yield_bonus": 0.0,
		"families": ["sword", "greatsword", "spear", "battleaxe", "sword_blade", "spear_head", "axe_head", "crossguard"],
	},
	"mason": {
		"name": "Mason",
		"base_shift": 0.40,
		"max_shift": 0.55,
		"alloy_yield_bonus": 0.0,
		"families": ["warhammer", "pickaxe", "hammer_head", "pickaxe_head", "reinforced_plate", "obsidian_steel"],
	},
	"carpenter": {
		"name": "Carpenter",
		"base_shift": 0.40,
		"max_shift": 0.54,
		"alloy_yield_bonus": 0.0,
		"families": ["bow", "bow_limb", "long_shaft", "tough_rod", "grip_handle", "shield"],
	},
	"enchanter": {
		"name": "Enchanter",
		"base_shift": 0.42,
		"max_shift": 0.55,
		"alloy_yield_bonus": 0.0,
		"families": ["staff", "runic_conduit", "staff_focus", "astral_electrum", "mystic_infusion"],
	},
	"alchemist": {
		"name": "Alchemist",
		"base_shift": 0.38,
		"max_shift": 0.52,
		"alloy_yield_bonus": 0.25,
		"families": ["molten_alloy", "alloy", "cryo_coolant", "taros_oil", "elemental_infusion", "fortune_amber"],
	},
	"tailor": {
		"name": "Tailor",
		"base_shift": 0.40,
		"max_shift": 0.54,
		"alloy_yield_bonus": 0.0,
		"families": ["claws", "bowstring", "wrapped_grip", "armor_lining", "binding"],
	},
}

## Live smeltery state
var smeltery_temp_c: float = AMBIENT_TEMP_C
var fuel_type: String = ""
var fuel_mb: float = 0.0
var molten_tanks: Dictionary = {} # material_id -> int (millibuckets)
var forged_weapons: Array[Dictionary] = []
var _weapon_serial: int = 0
var water_flow_system: WaterFlowSystem = null

## Diegetic 3D Smeltery visuals state
var _diegetic_visual_root: Node3D = null
var _crucible_basin_mesh: MeshInstance3D = null
var _crucible_mat: ShaderMaterial = null
var _pour_stream_mesh: MeshInstance3D = null
var _pour_stream_mat: ShaderMaterial = null
var _mold_molten_mesh: MeshInstance3D = null
var _mold_molten_mat: ShaderMaterial = null
var _ember_motes: Array[Dictionary] = []
var _ember_mat: StandardMaterial3D = null
var _hearth_light: OmniLight3D = null
var _diegetic_anim_time: float = 0.0


func _process(delta: float) -> void:
	if delta > 0.0 and _diegetic_visual_root != null and is_instance_valid(_diegetic_visual_root):
		update_diegetic_smeltery_visuals(delta)


func set_water_flow_system(wfs: WaterFlowSystem) -> void:
	water_flow_system = wfs


# ---------------------------------------------------------------------------
# 1. Multi-Block Molten Smeltery: Fuel, 2x Ore Melting & Live Alloying
# ---------------------------------------------------------------------------

func add_fuel(p_fuel_type: String, units: float = 1.0) -> Dictionary:
	var fkey: String = p_fuel_type.to_lower()
	if not SMELTERY_FUELS.has(fkey) or units <= 0.0:
		return {"ok": false, "reason": "invalid_fuel"}
	var spec: Dictionary = SMELTERY_FUELS[fkey] as Dictionary
	var added_mb: float = float(spec["fuel_mb_per_unit"]) * units
	fuel_type = fkey
	fuel_mb = minf(fuel_mb + added_mb, MAX_FUEL_MB)
	var target_temp: float = minf(float(spec["burn_temp_c"]), MAX_SMELTERY_TEMP_C)
	smeltery_temp_c = maxf(smeltery_temp_c, target_temp)
	smeltery_fueled.emit(fkey, smeltery_temp_c, fuel_mb)
	return {
		"ok": true,
		"fuel_type": fkey,
		"fuel_mb": fuel_mb,
		"smeltery_temp_c": smeltery_temp_c,
	}


func get_smeltery_temp_c() -> float:
	return smeltery_temp_c


func get_fuel_status() -> Dictionary:
	return {
		"fuel_type": fuel_type,
		"fuel_mb": fuel_mb,
		"max_fuel_mb": MAX_FUEL_MB,
		"smeltery_temp_c": smeltery_temp_c,
	}


func get_molten_mb(material_id: String) -> int:
	return int(molten_tanks.get(material_id.to_lower(), 0))


func get_total_molten_mb() -> int:
	var total: int = 0
	for v in molten_tanks.values():
		total += int(v)
	return total


func get_all_molten_tanks() -> Dictionary:
	return molten_tanks.duplicate(true)


func clear_smeltery() -> void:
	molten_tanks.clear()
	fuel_mb = 0.0
	fuel_type = ""
	smeltery_temp_c = AMBIENT_TEMP_C


func melt_item(material_id: String, form: String = "ore", count: int = 1) -> Dictionary:
	var mat_id: String = material_id.to_lower()
	if not MATERIALS.has(mat_id) or count <= 0:
		return {"ok": false, "reason": "unknown_material"}
	var spec: Dictionary = MATERIALS[mat_id] as Dictionary
	if not bool(spec.get("meltable", false)):
		return {"ok": false, "reason": "not_meltable"}

	var req_temp: float = float(spec.get("melt_temp_c", 800.0))
	if fuel_mb <= 0.0 or smeltery_temp_c < req_temp:
		return {
			"ok": false,
			"reason": "insufficient_heat",
			"required_temp_c": req_temp,
			"current_temp_c": smeltery_temp_c,
		}

	var unit_mb: int = ORE_MB
	match form.to_lower():
		"ore", "raw_ore":
			unit_mb = ORE_MB
		"ingot":
			unit_mb = INGOT_MB
		"nugget":
			unit_mb = NUGGET_MB
		_:
			unit_mb = INGOT_MB

	var add_mb: int = unit_mb * count
	if get_total_molten_mb() + add_mb > MAX_TANK_CAPACITY_MB:
		return {"ok": false, "reason": "tank_full"}

	var fuel_spec: Dictionary = SMELTERY_FUELS.get(fuel_type, SMELTERY_FUELS["coal"]) as Dictionary
	var fuel_cost: float = float(fuel_spec.get("melt_cost_mb", 20.0)) * float(count)
	fuel_mb = maxf(0.0, fuel_mb - fuel_cost)

	var new_total: int = get_molten_mb(mat_id) + add_mb
	molten_tanks[mat_id] = new_total
	material_melted.emit(mat_id, add_mb, new_total)
	return {
		"ok": true,
		"material_id": mat_id,
		"form": form.to_lower(),
		"added_mb": add_mb,
		"total_mb": new_total,
		"fuel_remaining_mb": fuel_mb,
	}


func mix_alloys(crafter_job: String = "") -> Dictionary:
	var norm_job: String = _normalize_job_id(crafter_job)
	var yield_mult: float = 1.0
	if JOB_SPECIALTIES.has(norm_job):
		yield_mult += float((JOB_SPECIALTIES[norm_job] as Dictionary).get("alloy_yield_bonus", 0.0))

	var produced: Dictionary = {}
	for recipe in ALLOY_RECIPES:
		var min_temp: float = float(recipe.get("min_temp_c", 900.0))
		if smeltery_temp_c < min_temp:
			continue
		var inputs: Dictionary = recipe["inputs"] as Dictionary
		var max_batches: int = 1000000
		for ing_id in inputs.keys():
			var req_per_batch: int = int(inputs[ing_id]) * ALLOY_BATCH_MB
			var avail: int = get_molten_mb(String(ing_id))
			var possible: int = avail / req_per_batch
			if possible < max_batches:
				max_batches = possible
		if max_batches <= 0:
			continue

		for ing_id in inputs.keys():
			var ing_key: String = String(ing_id)
			var spent: int = int(inputs[ing_id]) * ALLOY_BATCH_MB * max_batches
			var rem: int = get_molten_mb(ing_key) - spent
			if rem <= 0:
				molten_tanks.erase(ing_key)
			else:
				molten_tanks[ing_key] = rem

		var out_id: String = String(recipe["output"])
		var base_out_mb: int = int(recipe["output_ratio"]) * ALLOY_BATCH_MB * max_batches
		var final_out_mb: int = int(round(float(base_out_mb) * yield_mult))
		molten_tanks[out_id] = get_molten_mb(out_id) + final_out_mb
		produced[out_id] = int(produced.get(out_id, 0)) + final_out_mb
		alloy_mixed.emit(out_id, final_out_mb, norm_job)

	return {
		"ok": not produced.is_empty(),
		"produced": produced,
		"yield_multiplier": yield_mult,
		"tanks": molten_tanks.duplicate(true),
	}


func drain_molten_to_world(material_id: String, cell: Vector3i) -> bool:
	if water_flow_system == null:
		return false
	var mat_id: String = material_id.to_lower()
	if get_molten_mb(mat_id) < INGOT_MB:
		return false
	if not water_flow_system.place_fluid_source(cell, "molten_metal", mat_id):
		return false
	var rem: int = get_molten_mb(mat_id) - INGOT_MB
	if rem <= 0:
		molten_tanks.erase(mat_id)
	else:
		molten_tanks[mat_id] = rem
	return true


# ---------------------------------------------------------------------------
# 2. Modular Part Casting (Reusable Gold/Brass Casts)
# ---------------------------------------------------------------------------

func cast_part(part_type: String, material_id: String, use_tank: bool = true) -> Dictionary:
	var ptype: String = part_type.to_lower()
	var mat_id: String = material_id.to_lower()
	if not PART_CASTS.has(ptype):
		return {"ok": false, "reason": "unknown_part_cast"}
	if not MATERIALS.has(mat_id):
		return {"ok": false, "reason": "unknown_material"}

	var cast_spec: Dictionary = PART_CASTS[ptype] as Dictionary
	var mat_spec: Dictionary = MATERIALS[mat_id] as Dictionary
	var cost_mb: int = int(cast_spec["cost_mb"])

	if use_tank and bool(mat_spec.get("meltable", false)):
		var avail: int = get_molten_mb(mat_id)
		if avail < cost_mb:
			return {
				"ok": false,
				"reason": "insufficient_molten_metal",
				"required_mb": cost_mb,
				"available_mb": avail,
			}
		var rem: int = avail - cost_mb
		if rem <= 0:
			molten_tanks.erase(mat_id)
		else:
			molten_tanks[mat_id] = rem

	var traits: Array[String] = []
	var primary_trait: String = String(mat_spec.get("trait", ""))
	if not primary_trait.is_empty():
		traits.append(primary_trait)
	var secondary_trait: String = String(mat_spec.get("secondary_trait", ""))
	if not secondary_trait.is_empty() and not traits.has(secondary_trait):
		traits.append(secondary_trait)

	part_cast.emit(ptype, mat_id, cost_mb)
	return {
		"ok": true,
		"part_type": ptype,
		"slot": String(cast_spec["slot"]),
		"material_id": mat_id,
		"material_name": String(mat_spec["name"]),
		"cost_mb": cost_mb,
		"cast_reused": true,
		"traits": traits,
		"stats": {
			"base_damage": float(mat_spec["base_damage"]),
			"attack_speed": float(mat_spec["attack_speed"]),
			"durability": int(mat_spec["durability"]),
			"handle_multiplier": float(mat_spec["handle_multiplier"]),
			"mining_tier": int(mat_spec["mining_tier"]),
			"elemental_power": float(mat_spec["elemental_power"]),
		},
	}


# ---------------------------------------------------------------------------
# 3. Class / Starting Job Mastery Tier-Roll System
# ---------------------------------------------------------------------------

func _normalize_job_id(job_id: String) -> String:
	var key: String = job_id.strip_edges().to_lower()
	if JOB_ALIASES.has(key):
		return String(JOB_ALIASES[key])
	return key


func get_job_craft_bonus(job_id: String, craft_target: String, job_level: int = 1) -> Dictionary:
	var norm_job: String = _normalize_job_id(job_id)
	var target: String = craft_target.strip_edges().to_lower()
	var lvl: int = maxi(job_level, 1)

	if not JOB_SPECIALTIES.has(norm_job):
		return {
			"job_id": norm_job,
			"craft_target": target,
			"is_specialty": false,
			"tier_roll_shift": 0.0,
			"min_tier_floor": 0,
			"alloy_yield_bonus": 0.0,
			"specialty_families": [],
		}

	var spec: Dictionary = JOB_SPECIALTIES[norm_job] as Dictionary
	var families: Array = spec["families"] as Array
	var is_spec: bool = families.has(target)
	var shift: float = 0.0
	var floor_tier: int = 0

	if is_spec:
		var base_shift: float = float(spec["base_shift"])
		var max_shift: float = float(spec["max_shift"])
		shift = minf(base_shift + float(lvl - 1) * 0.02, max_shift)
		if lvl >= 10:
			floor_tier = 4 # Legendary minimum
		elif lvl >= 7:
			floor_tier = 3 # Epic minimum
		elif lvl >= 4:
			floor_tier = 2 # Rare minimum
		else:
			floor_tier = 1 # Uncommon minimum

	return {
		"job_id": norm_job,
		"craft_target": target,
		"is_specialty": is_spec,
		"tier_roll_shift": shift,
		"min_tier_floor": floor_tier,
		"alloy_yield_bonus": float(spec.get("alloy_yield_bonus", 0.0)),
		"specialty_families": families.duplicate(),
	}


func roll_quality_tier(crafter_job: String, craft_target: String, job_level: int = 1, rng_seed: int = -1) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	if rng_seed >= 0:
		rng.seed = rng_seed
	else:
		rng.randomize()

	var bonus: Dictionary = get_job_craft_bonus(crafter_job, craft_target, job_level)
	var base_roll: float = rng.randf()
	var level_shift: float = clampf(float(maxi(job_level, 1) - 1) * 0.025, 0.0, 0.25)
	var specialty_shift: float = float(bonus["tier_roll_shift"])
	var effective_score: float = base_roll + level_shift + specialty_shift

	var tier_idx: int = 0
	for i in range(QUALITY_TIERS.size()):
		if effective_score >= float(QUALITY_TIERS[i]["threshold"]):
			tier_idx = i

	var min_floor: int = int(bonus["min_tier_floor"])
	if tier_idx < min_floor:
		tier_idx = min_floor
	tier_idx = clampi(tier_idx, 0, QUALITY_TIERS.size() - 1)

	var tier_spec: Dictionary = QUALITY_TIERS[tier_idx] as Dictionary
	return {
		"tier": tier_idx,
		"id": String(tier_spec["id"]),
		"name": String(tier_spec["name"]),
		"multiplier": float(tier_spec["multiplier"]),
		"bonus_mod_slots": int(tier_spec["bonus_mod_slots"]),
		"color": String(tier_spec["color"]),
		"base_roll": base_roll,
		"effective_score": effective_score,
		"is_specialty": bool(bonus["is_specialty"]),
		"tier_roll_shift": specialty_shift,
		"min_tier_floor": min_floor,
	}


# ---------------------------------------------------------------------------
# 4. Modular Weapon / Tool Assembly & Upgrade Modifiers
# ---------------------------------------------------------------------------

func _resolve_part_entry(parts_dict: Dictionary, slot_key: String, expected_part_type: String) -> Dictionary:
	var raw: Variant = null
	if parts_dict.has(slot_key):
		raw = parts_dict[slot_key]
	elif parts_dict.has(expected_part_type):
		raw = parts_dict[expected_part_type]
	else:
		return {"ok": false, "reason": "missing_slot_" + slot_key}

	if raw is Dictionary:
		var d: Dictionary = raw as Dictionary
		if d.has("material_id") and MATERIALS.has(String(d["material_id"]).to_lower()):
			return d
		return {"ok": false, "reason": "invalid_part_dict_" + slot_key}
	if raw is String:
		return cast_part(expected_part_type, String(raw), false)
	return {"ok": false, "reason": "invalid_part_value_" + slot_key}


func assemble_weapon(weapon_type: String, parts_dict: Dictionary, crafter_job: String = "", job_level: int = 1, rng_seed: int = -1) -> Dictionary:
	var wtype: String = weapon_type.strip_edges().to_lower()
	if not WEAPON_BLUEPRINTS.has(wtype):
		return {"ok": false, "reason": "unknown_weapon_type"}

	var bp: Dictionary = WEAPON_BLUEPRINTS[wtype] as Dictionary
	var head_part: Dictionary = _resolve_part_entry(parts_dict, "head", String(bp["head"]))
	var conn_part: Dictionary = _resolve_part_entry(parts_dict, "connector", String(bp["connector"]))
	var handle_part: Dictionary = _resolve_part_entry(parts_dict, "handle", String(bp["handle"]))

	if not bool(head_part.get("ok", false)):
		return {"ok": false, "reason": String(head_part.get("reason", "missing_head"))}
	if not bool(conn_part.get("ok", false)):
		return {"ok": false, "reason": String(conn_part.get("reason", "missing_connector"))}
	if not bool(handle_part.get("ok", false)):
		return {"ok": false, "reason": String(handle_part.get("reason", "missing_handle"))}

	var head_mat: Dictionary = MATERIALS[String(head_part["material_id"])] as Dictionary
	var conn_mat: Dictionary = MATERIALS[String(conn_part["material_id"])] as Dictionary
	var handle_mat: Dictionary = MATERIALS[String(handle_part["material_id"])] as Dictionary

	var head_cast: Dictionary = PART_CASTS[String(head_part.get("part_type", bp["head"]))] as Dictionary
	var conn_cast: Dictionary = PART_CASTS[String(conn_part.get("part_type", bp["connector"]))] as Dictionary
	var handle_cast: Dictionary = PART_CASTS[String(handle_part.get("part_type", bp["handle"]))] as Dictionary

	var tier_roll: Dictionary = roll_quality_tier(crafter_job, wtype, job_level, rng_seed)
	var tier_mult: float = float(tier_roll["multiplier"])

	var raw_damage: float = (float(head_mat["base_damage"]) * float(head_cast.get("damage_scale", 1.0)) + float(conn_cast.get("damage_bonus", 0.0))) * float(bp["damage_mult"])
	var final_damage: float = snappedf(raw_damage * tier_mult, 0.01)

	var raw_speed: float = (float(head_mat["attack_speed"]) * float(head_cast.get("speed_scale", 1.0)) + float(handle_cast.get("speed_bonus", 0.0))) * float(bp["speed_mult"])
	var final_speed: float = snappedf(clampf(raw_speed * (0.95 + 0.05 * tier_mult), 0.35, 3.0), 0.01)

	var handle_mult: float = float(handle_mat["handle_multiplier"]) + float(handle_cast.get("handle_mult_bonus", 0.0))
	var base_dur: float = float(head_mat["durability"]) * float(head_cast.get("durability_scale", 1.0)) + float(conn_cast.get("durability_bonus", 50)) + float(conn_mat["durability"]) * 0.25
	var final_durability: int = int(round(base_dur * handle_mult * tier_mult))

	var mining_tier: int = int(head_mat["mining_tier"])
	var elemental_power: float = snappedf((float(head_mat["elemental_power"]) + float(conn_mat["elemental_power"]) * 0.5 + float(conn_cast.get("elemental_bonus", 0.0))) * tier_mult, 0.01)

	# Aggregate unique material traits from all 3 parts.
	var traits: Array[String] = []
	for p in [head_part, conn_part, handle_part]:
		var pt: Variant = (p as Dictionary).get("traits", [])
		if pt is Array:
			for tr in (pt as Array):
				var tname: String = String(tr)
				if not tname.is_empty() and not traits.has(tname):
					traits.append(tname)

	var max_mod_slots: int = clampi(int(bp["base_mod_slots"]) + int(tier_roll["bonus_mod_slots"]), 3, 5)
	_weapon_serial += 1
	var weapon_id: String = "%s_%s_%d" % [String(head_part["material_id"]), wtype, _weapon_serial]
	var display_name: String = "%s %s %s" % [String(tier_roll["name"]), String(head_mat["name"]), String(bp["name"]).replace("Modular ", "")]

	var weapon: Dictionary = {
		"ok": true,
		"id": weapon_id,
		"name": display_name,
		"weapon_type": wtype,
		"tier": int(tier_roll["tier"]),
		"tier_id": String(tier_roll["id"]),
		"tier_name": String(tier_roll["name"]),
		"tier_multiplier": tier_mult,
		"crafter_job": _normalize_job_id(crafter_job),
		"crafter_level": maxi(job_level, 1),
		"is_specialty_craft": bool(tier_roll["is_specialty"]),
		"damage": final_damage,
		"attack_speed": final_speed,
		"durability": final_durability,
		"max_durability": final_durability,
		"mining_tier": mining_tier,
		"elemental_power": elemental_power,
		"loot_bonus": 0.0,
		"traits": traits,
		"parts": {
			"head": String(head_part["material_id"]),
			"connector": String(conn_part["material_id"]),
			"handle": String(handle_part["material_id"]),
		},
		"modifiers": [],
		"max_modifier_slots": max_mod_slots,
	}

	forged_weapons.append(weapon)
	weapon_assembled.emit(weapon_id, wtype, String(tier_roll["name"]), _normalize_job_id(crafter_job))
	return weapon


func apply_modifier(weapon_dict: Dictionary, mod_id: String, crafter_job: String = "") -> Dictionary:
	var mkey: String = mod_id.strip_edges().to_lower()
	if not MODIFIERS.has(mkey):
		return {"ok": false, "reason": "unknown_modifier"}
	if not weapon_dict.has("modifiers") or not weapon_dict.has("max_modifier_slots"):
		return {"ok": false, "reason": "invalid_weapon"}

	var mods: Array = weapon_dict["modifiers"] as Array
	var max_slots: int = int(weapon_dict["max_modifier_slots"])
	if mods.size() >= max_slots:
		return {
			"ok": false,
			"reason": "no_modifier_slots_remaining",
			"slots_used": mods.size(),
			"slots_max": max_slots,
		}

	var spec: Dictionary = MODIFIERS[mkey] as Dictionary
	var stat_key: String = String(spec["stat"])
	var amount: float = float(spec["amount"])
	var norm_job: String = _normalize_job_id(crafter_job)
	if mkey == "mystic_infusion" and norm_job == "enchanter":
		amount *= 1.30
	elif mkey == "fortune_amber" and norm_job == "alchemist":
		amount *= 1.25

	if stat_key == "durability":
		var add_dur: int = int(round(amount))
		weapon_dict["durability"] = int(weapon_dict.get("durability", 0)) + add_dur
		weapon_dict["max_durability"] = int(weapon_dict.get("max_durability", 0)) + add_dur
	else:
		weapon_dict[stat_key] = snappedf(float(weapon_dict.get(stat_key, 0.0)) + amount, 0.01)

	mods.append(mkey)
	weapon_dict["modifiers"] = mods
	modifier_applied.emit(String(weapon_dict.get("id", "")), mkey, mods.size(), max_slots)
	return {
		"ok": true,
		"modifier": mkey,
		"stat": stat_key,
		"amount_applied": amount,
		"slots_used": mods.size(),
		"slots_max": max_slots,
		"weapon": weapon_dict,
	}


# ---------------------------------------------------------------------------
# 5. Diegetic 3D Molten Smeltery & Casting Pour Visuals (Headless-Safe)
# ---------------------------------------------------------------------------

func _make_smeltery_mat(albedo: Color, rough: float = 0.72, metal: float = 0.0, emit: Color = Color.BLACK, emit_energy: float = 0.0) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = albedo
	mat.roughness = rough
	mat.metallic = metal
	if emit_energy > 0.001:
		mat.emission_enabled = true
		mat.emission = emit
		mat.emission_energy_multiplier = emit_energy
	return mat


func _add_smeltery_box(parent: Node3D, node_name: String, size: Vector3, pos: Vector3, mat: Material, rot_deg: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.position = pos
	mi.rotation_degrees = rot_deg
	mi.material_override = mat
	parent.add_child(mi)
	return mi


func _add_smeltery_cyl(parent: Node3D, node_name: String, top_r: float, bot_r: float, height: float, pos: Vector3, mat: Material, segs: int = 12) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var cm := CylinderMesh.new()
	cm.top_radius = top_r
	cm.bottom_radius = bot_r
	cm.height = height
	cm.radial_segments = segs
	mi.mesh = cm
	mi.position = pos
	mi.material_override = mat
	parent.add_child(mi)
	return mi


func get_diegetic_visual_root() -> Node3D:
	return _diegetic_visual_root


func get_diegetic_heat_factor() -> float:
	return clampf((get_smeltery_temp_c() - AMBIENT_TEMP_C) / maxf(1.0, MAX_SMELTERY_TEMP_C - AMBIENT_TEMP_C), 0.0, 1.0)


func build_diegetic_smeltery_visuals(parent: Node3D, world_pos: Vector3) -> Node3D:
	if parent == null:
		return null

	if _diegetic_visual_root != null and is_instance_valid(_diegetic_visual_root):
		if _diegetic_visual_root.get_parent() != parent:
			if _diegetic_visual_root.get_parent() != null:
				_diegetic_visual_root.get_parent().remove_child(_diegetic_visual_root)
			parent.add_child(_diegetic_visual_root)
		for child in _diegetic_visual_root.get_children():
			_diegetic_visual_root.remove_child(child)
			child.queue_free()
	else:
		_diegetic_visual_root = Node3D.new()
		_diegetic_visual_root.name = "DiegeticMoltenSmeltery"
		parent.add_child(_diegetic_visual_root)

	_diegetic_visual_root.position = world_pos
	_ember_motes.clear()

	var mat_seared_stone: Material = OmniSurfaceLibrary.get_preset_material("biome_ash", {"primary_albedo": Color(0.36, 0.34, 0.35, 1.0), "base_roughness": 0.88, "state_mud_grime": 0.35})
	var mat_dressed_stone: Material = OmniSurfaceLibrary.get_preset_material("masonry_stone", {"primary_albedo": Color(0.60, 0.57, 0.53, 1.0), "base_roughness": 0.82, "state_mud_grime": 0.42})
	var mat_iron: Material = OmniSurfaceLibrary.get_preset_material("rusted_engine", {"primary_albedo": Color(0.28, 0.29, 0.32, 1.0), "base_roughness": 0.54, "metallic_base": 0.88})
	var mat_brass: Material = OmniSurfaceLibrary.get_preset_material("brass_clockwork", {"primary_albedo": Color(0.86, 0.68, 0.28, 1.0)})

	_crucible_mat = OmniSurfaceLibrary.get_preset_material("fluid_molten_metal", {"flow_speed": 0.42, "wave_amplitude": 0.010, "emission_energy": 2.4})
	_pour_stream_mat = OmniSurfaceLibrary.get_preset_material("fluid_molten_metal", {"flow_speed": 1.65, "wave_amplitude": 0.008, "emission_energy": 3.1})
	_mold_molten_mat = OmniSurfaceLibrary.get_preset_material("fluid_molten_metal", {"flow_speed": 0.28, "wave_amplitude": 0.006, "emission_energy": 2.2})
	_ember_mat = _make_smeltery_mat(Color(1.0, 0.72, 0.22), 0.15, 0.0, Color(1.0, 0.62, 0.14), 2.0)

	# 1. Grounded Carved Stone Furnace Hearth (deep base skirt prevents slope floating)
	var hearth := Node3D.new()
	hearth.name = "SmelteryStoneHearth"
	_diegetic_visual_root.add_child(hearth)

	_add_smeltery_box(hearth, "SmelteryFoundationPad", Vector3(3.6, 2.0, 3.4), Vector3(0.0, -0.96, 0.2), mat_dressed_stone)
	_add_smeltery_box(hearth, "HearthPlinth", Vector3(2.8, 0.42, 2.3), Vector3(0.0, 0.21, -0.15), mat_seared_stone)
	# Multi-block crucible chamber side & rear walls
	_add_smeltery_box(hearth, "HearthWallL", Vector3(0.46, 1.95, 2.1), Vector3(-1.05, 1.38, -0.15), mat_seared_stone)
	_add_smeltery_box(hearth, "HearthWallR", Vector3(0.46, 1.95, 2.1), Vector3(1.05, 1.38, -0.15), mat_seared_stone)
	_add_smeltery_box(hearth, "HearthWallBack", Vector3(2.4, 2.10, 0.48), Vector3(0.0, 1.45, -0.96), mat_seared_stone)
	_add_smeltery_box(hearth, "HearthFrontApron", Vector3(1.66, 0.88, 0.36), Vector3(0.0, 0.84, 0.72), mat_seared_stone)
	_add_smeltery_box(hearth, "HearthFrontLintel", Vector3(2.56, 0.40, 0.50), Vector3(0.0, 2.28, 0.72), mat_dressed_stone)
	# Iron reinforcement straps & rivets wrapping the seared furnace
	for by in [0.62, 1.52, 2.14]:
		_add_smeltery_box(hearth, "IronBand_%.2f" % by, Vector3(2.64, 0.10, 2.24), Vector3(0.0, by, -0.15), mat_iron)
	# Tapered chimney hood + brass collar
	_add_smeltery_cyl(hearth, "SmelteryChimneyHood", 0.56, 1.18, 1.25, Vector3(0.0, 3.05, -0.20), mat_seared_stone, 8)
	_add_smeltery_cyl(hearth, "SmelteryFlueStack", 0.46, 0.52, 1.10, Vector3(0.0, 4.15, -0.20), mat_iron, 8)
	_add_smeltery_cyl(hearth, "SmelteryFlueCollar", 0.58, 0.58, 0.16, Vector3(0.0, 3.66, -0.20), mat_brass, 8)
	# Side Fuel Reservoir Tank (left flank)
	_add_smeltery_cyl(hearth, "FuelTankBody", 0.42, 0.42, 1.45, Vector3(-1.62, 0.92, -0.25), mat_iron, 10)
	_add_smeltery_cyl(hearth, "FuelTankSightGlass", 0.18, 0.18, 0.92, Vector3(-1.62, 0.92, 0.18), _crucible_mat, 8)

	# 2. Pulsing Glowing Molten Crucible Basin
	_crucible_basin_mesh = _add_smeltery_box(
		_diegetic_visual_root,
		"MoltenCrucibleBasin",
		Vector3(1.58, 0.24, 1.32),
		Vector3(0.0, 1.30, -0.10),
		_crucible_mat
	)
	_crucible_basin_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	# 3. Brass Casting Spout + Animated Glowing Orange Molten Pouring Stream
	_add_smeltery_box(_diegetic_visual_root, "CastingBrassSpout", Vector3(0.32, 0.22, 0.58), Vector3(0.0, 1.42, 1.06), mat_brass)
	_add_smeltery_cyl(_diegetic_visual_root, "CastingSpoutNozzle", 0.11, 0.08, 0.18, Vector3(0.0, 1.28, 1.32), mat_brass, 8)

	_pour_stream_mesh = _add_smeltery_cyl(
		_diegetic_visual_root,
		"MoltenPouringStream",
		0.075,
		0.062,
		0.68,
		Vector3(0.0, 0.94, 1.32),
		_pour_stream_mat,
		8
	)
	_pour_stream_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	# 4. Casting Ingot Mold Table positioned cleanly under the pouring stream
	var mold := Node3D.new()
	mold.name = "CastingIngotMold"
	mold.position = Vector3(0.0, 0.0, 1.32)
	_diegetic_visual_root.add_child(mold)

	_add_smeltery_box(mold, "CastingTableBase", Vector3(1.12, 0.56, 0.86), Vector3(0.0, 0.28, 0.0), mat_dressed_stone)
	_add_smeltery_box(mold, "CastingTableIronRim", Vector3(1.18, 0.12, 0.92), Vector3(0.0, 0.58, 0.0), mat_iron)
	# Brass ingot cast frame borders
	_add_smeltery_box(mold, "IngotCastFrameN", Vector3(0.76, 0.12, 0.09), Vector3(0.0, 0.67, -0.22), mat_brass)
	_add_smeltery_box(mold, "IngotCastFrameS", Vector3(0.76, 0.12, 0.09), Vector3(0.0, 0.67, 0.22), mat_brass)
	_add_smeltery_box(mold, "IngotCastFrameW", Vector3(0.09, 0.12, 0.52), Vector3(-0.34, 0.67, 0.0), mat_brass)
	_add_smeltery_box(mold, "IngotCastFrameE", Vector3(0.09, 0.12, 0.52), Vector3(0.34, 0.67, 0.0), mat_brass)

	_mold_molten_mesh = _add_smeltery_box(
		mold,
		"MoltenIngotFill",
		Vector3(0.58, 0.09, 0.34),
		Vector3(0.0, 0.66, 0.0),
		_mold_molten_mat
	)
	_mold_molten_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	# 5. Rising Amber Ember Motes (8 floating glowing sparks rising dynamically with temperature)
	for ei in range(8):
		var mote := _add_smeltery_box(
			_diegetic_visual_root,
			"SmelteryEmberMote_%d" % ei,
			Vector3(0.07, 0.07, 0.07),
			Vector3(0.0, 1.45, 0.2),
			_ember_mat
		)
		mote.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var from_pour: bool = (ei % 3 == 0)
		_ember_motes.append({
			"node": mote,
			"phase": float(ei) / 8.0,
			"origin": Vector3(0.0, 0.76, 1.32) if from_pour else Vector3(0.0, 1.44, -0.08),
			"radius": 0.22 if from_pour else 0.52,
			"rise_h": 1.35 if from_pour else 2.45,
			"angle_offset": float(ei) * 1.15,
		})

	# 6. Warm Practical Hearth Light (shadow_enabled = false for GL Compatibility & 8GB budget)
	_hearth_light = OmniLight3D.new()
	_hearth_light.name = "SmelteryHearthLight"
	_hearth_light.position = Vector3(0.0, 1.75, 1.25)
	_hearth_light.light_color = Color(1.0, 0.62, 0.24)
	_hearth_light.omni_range = 13.5
	_hearth_light.shadow_enabled = false
	_hearth_light.light_bake_mode = Light3D.BAKE_DISABLED
	_diegetic_visual_root.add_child(_hearth_light)

	update_diegetic_smeltery_visuals(0.0)
	return _diegetic_visual_root


func update_diegetic_smeltery_visuals(delta: float) -> void:
	if _diegetic_visual_root == null or not is_instance_valid(_diegetic_visual_root):
		return
	if delta > 0.0:
		_diegetic_anim_time += delta

	var heat_t: float = get_diegetic_heat_factor()
	var pulse_freq: float = lerpf(2.0, 6.2, heat_t)
	var pulse: float = 0.5 + 0.5 * sin(_diegetic_anim_time * pulse_freq)
	var stream_pulse: float = 0.5 + 0.5 * sin(_diegetic_anim_time * (pulse_freq * 1.65) + 0.9)

	# Color shifts from deep smoldering ember red -> blazing molten amber-orange -> white-gold at 1450C
	var cool_col := Color(0.68, 0.20, 0.06)
	var hot_col := Color(1.0, 0.52, 0.10)
	var peak_col := Color(1.0, 0.84, 0.34)
	var molten_col: Color = cool_col.lerp(hot_col, clampf(heat_t * 1.35, 0.0, 1.0)).lerp(peak_col, clampf((heat_t - 0.65) / 0.35, 0.0, 1.0))

	if _crucible_mat != null:
		_crucible_mat.set_shader_parameter("shallow_color", molten_col)
		_crucible_mat.set_shader_parameter("deep_color", molten_col.darkened(0.55))
		_crucible_mat.set_shader_parameter("emission_tint", molten_col)
		_crucible_mat.set_shader_parameter("emission_energy", lerpf(0.75, 3.65, heat_t) + pulse * lerpf(0.15, 0.65, heat_t))
	if _crucible_basin_mesh != null and is_instance_valid(_crucible_basin_mesh):
		_crucible_basin_mesh.position.y = 1.28 + heat_t * 0.06 + sin(_diegetic_anim_time * 3.0) * 0.015

	if _pour_stream_mat != null:
		var stream_col: Color = molten_col.lightened(0.14 * heat_t)
		_pour_stream_mat.set_shader_parameter("shallow_color", stream_col)
		_pour_stream_mat.set_shader_parameter("deep_color", stream_col.darkened(0.45))
		_pour_stream_mat.set_shader_parameter("emission_tint", stream_col)
		_pour_stream_mat.set_shader_parameter("emission_energy", lerpf(0.85, 4.25, heat_t) + stream_pulse * lerpf(0.18, 0.75, heat_t))
	if _pour_stream_mesh != null and is_instance_valid(_pour_stream_mesh):
		var thickness_s: float = lerpf(0.58, 1.18, heat_t) + stream_pulse * 0.14
		_pour_stream_mesh.scale = Vector3(thickness_s, 1.0 + 0.04 * sin(_diegetic_anim_time * 9.0), thickness_s)

	if _mold_molten_mat != null:
		_mold_molten_mat.set_shader_parameter("shallow_color", molten_col)
		_mold_molten_mat.set_shader_parameter("deep_color", molten_col.darkened(0.55))
		_mold_molten_mat.set_shader_parameter("emission_tint", molten_col)
		_mold_molten_mat.set_shader_parameter("emission_energy", lerpf(0.65, 3.35, heat_t) + pulse * lerpf(0.12, 0.55, heat_t))
	if _mold_molten_mesh != null and is_instance_valid(_mold_molten_mesh):
		var fill_scale_y: float = lerpf(0.45, 1.15, heat_t) + 0.08 * pulse
		_mold_molten_mesh.scale = Vector3(1.0, fill_scale_y, 1.0)

	if _ember_mat != null:
		_ember_mat.emission = molten_col.lightened(0.25)
		_ember_mat.emission_energy_multiplier = lerpf(0.85, 3.60, heat_t)

	var rise_speed: float = lerpf(0.22, 0.88, heat_t)
	for entry in _ember_motes:
		var mote: Node3D = entry.get("node", null) as Node3D
		if mote == null or not is_instance_valid(mote):
			continue
		var u: float = fposmod(float(entry["phase"]) + _diegetic_anim_time * rise_speed, 1.0)
		var orig: Vector3 = entry["origin"] as Vector3
		var rad: float = float(entry["radius"]) * (0.45 + 0.55 * u)
		var ang: float = float(entry["angle_offset"]) + _diegetic_anim_time * (1.8 + heat_t * 2.2) + u * TAU
		var rise_h: float = float(entry["rise_h"]) * lerpf(0.60, 1.18, heat_t)
		mote.position = orig + Vector3(cos(ang) * rad, u * rise_h, sin(ang) * rad)
		var size_t: float = sin(u * PI) * lerpf(0.55, 1.35, heat_t)
		mote.scale = Vector3.ONE * maxf(0.05, size_t)
		mote.rotation = Vector3(ang * 0.7, ang, ang * 0.5)

	if _hearth_light != null and is_instance_valid(_hearth_light):
		_hearth_light.light_color = Color(1.0, 0.54, 0.18).lerp(Color(1.0, 0.76, 0.36), heat_t)
		_hearth_light.light_energy = lerpf(0.65, 2.55, heat_t) + pulse * lerpf(0.08, 0.35, heat_t)


# ---------------------------------------------------------------------------
# Serialization
# ---------------------------------------------------------------------------

func to_dict() -> Dictionary:
	return {
		"smeltery_temp_c": smeltery_temp_c,
		"fuel_type": fuel_type,
		"fuel_mb": fuel_mb,
		"molten_tanks": molten_tanks.duplicate(true),
		"weapon_serial": _weapon_serial,
		"forged_weapons": forged_weapons.duplicate(true),
	}


func from_dict(data: Dictionary) -> void:
	smeltery_temp_c = float(data.get("smeltery_temp_c", AMBIENT_TEMP_C))
	fuel_type = String(data.get("fuel_type", ""))
	fuel_mb = float(data.get("fuel_mb", 0.0))
	molten_tanks.clear()
	var tanks_var: Variant = data.get("molten_tanks", {})
	if tanks_var is Dictionary:
		for k in (tanks_var as Dictionary).keys():
			molten_tanks[String(k)] = int((tanks_var as Dictionary)[k])
	_weapon_serial = int(data.get("weapon_serial", 0))
	forged_weapons.clear()
	var w_var: Variant = data.get("forged_weapons", [])
	if w_var is Array:
		for item in (w_var as Array):
			if item is Dictionary:
				forged_weapons.append((item as Dictionary).duplicate(true))
