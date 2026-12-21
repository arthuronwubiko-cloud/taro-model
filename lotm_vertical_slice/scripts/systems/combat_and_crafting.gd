class_name CombatAndCraftingSystem
extends Node

## Blox Fruits-style Acquisition & Hotbar System + Combat/Crafting:
## - Hotbar Slots: 1=Combat (always owned), 2=Weapon (must acquire), 3=Grappling Hook (must acquire), 4=Arcane Path (must awaken)
## - Skills: Z / X / C per active hotbar slot with cooldowns
## - Gunplay (bloom/recoil/ADS/headshots), Semi & Critical Parry, Realistic Forge, Ritual Cauldron, Merchant Shop

signal combat_event(message: String)
signal survival_changed()
signal item_crafted(item_name: String, rarity: int)
signal loadout_changed()

# Blox Fruits 4-slot hotbar (1=Combat, 2=Weapon, 3=Grappling Hook, 4=Arcane Path)
var active_slot: int = 1

# Acquisition inventories (start EMPTY — player must buy/forge/unlock!)
var owned_weapons: Array[Dictionary] = [] # [{ "index": int, "rarity": int }]
var equipped_owned_weapon_pos: int = -1

var owned_hooks: Array[int] = [] # Array of GameCatalog.GrapplingHookType
var equipped_owned_hook_pos: int = -1

# Skill cooldowns for Z, X, C
var skill_cooldowns := {"Z": 0.0, "X": 0.0, "C": 0.0}

# Gunplay state
var gun_bloom: float = 0.0
var is_aiming_ads: bool = false

# Parry state
var parry_window_timer: float = 0.0
var parry_cooldown_timer: float = 0.0
const CRITICAL_PARRY_WINDOW := 0.16
const SEMI_PARRY_WINDOW := 0.36

# Survival state
var hunger: float = 100.0
var hydration: float = 100.0
var active_statuses: Array[String] = []
var survival_active: bool = false
var _last_logged_hunger: int = 100
var _last_logged_hydration: int = 100

# Crafting inventory
var materials := {
	"Iron Ingot": 4,
	"Spirit Crystal": 2,
	"Hardwood": 4,
	"Astral Essence": 1,
	"Moonlight Herb": 2,
	"Stone Block": 8
}

# Arcane Mod Cards installed on current weapon
var polarity_mods: Array[Dictionary] = [
	{"name": "Serrated Edge", "polarity": "Solaris", "dmg_bonus": 0.20},
	{"name": "Aether Conduit", "polarity": "Umbra", "dmg_bonus": 0.15}
]

# Armor & Shields
var equipped_armor: Dictionary = {}
var owned_armors: Array[Dictionary] = []
var equipped_shield: String = ""
var owned_shields: Array[String] = []

# Optional Skill Tree link (set by main.gd) so [Z]/[X]/[C] damage & cooldown nodes apply.
var skill_tree: SkillTreeSystem = null

## Single entry point for adding crafting materials & creature drops.
func add_material(item_name: String, qty: int = 1) -> void:
	materials[item_name] = int(materials.get(item_name, 0)) + qty

func get_material(item_name: String) -> int:
	return int(materials.get(item_name, 0))

func clear_inventory() -> void:
	owned_weapons.clear()
	equipped_owned_weapon_pos = -1
	owned_hooks.clear()
	equipped_owned_hook_pos = -1
	owned_armors.clear()
	equipped_armor = {}
	owned_shields.clear()
	equipped_shield = ""
	materials.clear()
	active_slot = 1
	loadout_changed.emit()

func equip_shield(shield_name: String) -> bool:
	var clean := shield_name.strip_edges()
	if clean.is_empty():
		equipped_shield = ""
		loadout_changed.emit()
		return true
	if not owned_shields.has(clean):
		owned_shields.append(clean)
	equipped_shield = clean
	loadout_changed.emit()
	return true

func consume_supply_item(item_name: String, progression: ProgressionSystem = null) -> Dictionary:
	if not consume_material(item_name, 1):
		return {"ok": false, "message": "No %s left." % item_name}
	var low := item_name.to_lower()
	if low.contains("health") or low.contains("ration"):
		if progression:
			progression.hp = minf(progression.max_hp, progression.hp + (45.0 if low.contains("health") else 25.0))
			progression.stats_changed.emit()
		if low.contains("ration"):
			hunger = minf(100.0, hunger + 30.0)
			survival_changed.emit()
		return {"ok": true, "message": "Used %s!" % item_name}
	if low.contains("spirit") or low.contains("water"):
		if progression:
			progression.spirituality = minf(progression.max_spirituality, progression.spirituality + (40.0 if low.contains("spirit") else 12.0))
			progression.stats_changed.emit()
		if low.contains("water"):
			hydration = minf(100.0, hydration + 35.0)
			survival_changed.emit()
		return {"ok": true, "message": "Used %s!" % item_name}
	return {"ok": true, "message": "Consumed %s." % item_name}

func consume_material(item_name: String, qty: int) -> bool:
	if qty <= 0:
		return true
	var cur := get_material(item_name)
	if cur < qty:
		return false
	materials[item_name] = cur - qty
	return true

func _process(delta: float) -> void:
	if parry_window_timer > 0.0:
		parry_window_timer = maxf(0.0, parry_window_timer - delta)
	if parry_cooldown_timer > 0.0:
		parry_cooldown_timer = maxf(0.0, parry_cooldown_timer - delta)

	for k in skill_cooldowns.keys():
		if float(skill_cooldowns[k]) > 0.0:
			skill_cooldowns[k] = maxf(0.0, float(skill_cooldowns[k]) - delta)

	gun_bloom = maxf(0.0, gun_bloom - delta * 2.2)

	if not survival_active:
		return
	hunger = maxf(0.0, hunger - delta * 0.05)
	hydration = maxf(0.0, hydration - delta * 0.08)
	var h_int := int(hunger)
	var w_int := int(hydration)
	if h_int != _last_logged_hunger or w_int != _last_logged_hydration:
		_last_logged_hunger = h_int
		_last_logged_hydration = w_int
		survival_changed.emit()

func has_any_weapon() -> bool:
	return not owned_weapons.is_empty() and equipped_owned_weapon_pos >= 0

func has_any_hook() -> bool:
	return not owned_hooks.is_empty() and equipped_owned_hook_pos >= 0

func is_slot_unlocked(slot: int, progression: ProgressionSystem) -> bool:
	match slot:
		1:
			return true # Combat / Fists always unlocked
		2:
			return has_any_weapon()
		3:
			return has_any_hook()
		4:
			return progression != null and progression.pathway != "Unawakened Mortal"
	return false

func select_hotbar_slot(slot: int, progression: ProgressionSystem) -> bool:
	if slot < 1 or slot > 4:
		return false
	if not is_slot_unlocked(slot, progression):
		match slot:
			2:
				combat_event.emit("Slot [2] Weapon LOCKED — Buy at Merchant or Forge one first [E]!")
			3:
				combat_event.emit("Slot [3] Grappling Hook LOCKED — Acquire one at Merchant [E]!")
			4:
				combat_event.emit("Slot [4] Arcane Path LOCKED — Explore the map and find an Unknown Pathway Shrine [E]!")
		return false
	active_slot = slot
	loadout_changed.emit()
	combat_event.emit("Selected Slot [%d]: %s" % [slot, get_slot_display_name(slot, progression)])
	return true

func cycle_hotbar_slot(step: int, progression: ProgressionSystem) -> void:
	for i in range(1, 5):
		var candidate := ((active_slot - 1 + step * i) % 4 + 4) % 4 + 1
		if is_slot_unlocked(candidate, progression):
			select_hotbar_slot(candidate, progression)
			return

func get_slot_display_name(slot: int, progression: ProgressionSystem) -> String:
	match slot:
		1:
			return "Combat"
		2:
			if has_any_weapon():
				var w := get_equipped_weapon()
				return String(w["name"])
			return "Weapon (Locked)"
		3:
			if has_any_hook():
				var spec := get_equipped_hook_spec()
				return String(spec["name"])
			return "Hook (Locked)"
		4:
			if progression and progression.pathway != "Unawakened Mortal":
				return "%s (Seq %d)" % [progression.pathway, progression.sequence_rank]
			return "Arcane Path (Locked)"
	return "Empty"

func get_equipped_weapon() -> Dictionary:
	if not has_any_weapon():
		return {"name": "Bare Fists", "type": "melee", "dmg": 14, "lvl": 1, "profile": "TIMBER_LEATHER_AND_BONE"}
	var entry: Dictionary = owned_weapons[equipped_owned_weapon_pos]
	return GameCatalog.WEAPONS[int(entry["index"]) % GameCatalog.WEAPONS.size()]

func get_equipped_weapon_rarity() -> int:
	if not has_any_weapon():
		return GameCatalog.LootRarity.COMMON
	return int(owned_weapons[equipped_owned_weapon_pos]["rarity"])

func get_equipped_hook_spec() -> Dictionary:
	if not has_any_hook():
		return {}
	var hook_type: int = owned_hooks[equipped_owned_hook_pos]
	return GameCatalog.GRAPPLING_HOOK_SPECS[hook_type]

func acquire_weapon(weapon_index: int, rarity: int = GameCatalog.LootRarity.COMMON) -> Dictionary:
	var idx := weapon_index % GameCatalog.WEAPONS.size()
	owned_weapons.append({"index": idx, "rarity": rarity})
	equipped_owned_weapon_pos = owned_weapons.size() - 1
	var w: Dictionary = GameCatalog.WEAPONS[idx]
	loadout_changed.emit()
	return w

func acquire_hook(hook_type: int) -> Dictionary:
	if not owned_hooks.has(hook_type):
		owned_hooks.append(hook_type)
	equipped_owned_hook_pos = owned_hooks.find(hook_type)
	var spec: Dictionary = GameCatalog.GRAPPLING_HOOK_SPECS[hook_type]
	loadout_changed.emit()
	return spec

func cycle_owned_weapon() -> void:
	if owned_weapons.size() <= 1:
		return
	equipped_owned_weapon_pos = (equipped_owned_weapon_pos + 1) % owned_weapons.size()
	loadout_changed.emit()
	var w := get_equipped_weapon()
	combat_event.emit("Equipped Weapon: %s [%s]" % [w["name"], GameCatalog.RARITY_NAMES[get_equipped_weapon_rarity()]])

func cycle_owned_hook() -> void:
	if owned_hooks.size() <= 1:
		return
	equipped_owned_hook_pos = (equipped_owned_hook_pos + 1) % owned_hooks.size()
	loadout_changed.emit()
	var spec := get_equipped_hook_spec()
	combat_event.emit("Equipped Hook: %s" % spec["name"])

func trigger_parry(bonus_window: float = 0.0) -> String:
	if parry_cooldown_timer > 0.0:
		return "COOLDOWN"
	parry_window_timer = SEMI_PARRY_WINDOW + bonus_window
	parry_cooldown_timer = 0.75
	combat_event.emit("Parry Stance Ready!")
	return "READY"

func evaluate_incoming_hit(raw_damage: float, reflect_mult: float = 1.0) -> Dictionary:
	if parry_window_timer > (SEMI_PARRY_WINDOW - CRITICAL_PARRY_WINDOW):
		parry_window_timer = 0.0
		combat_event.emit("CRITICAL PARRY! Counter-stunned attacker!")
		return {"result": "CRITICAL_PARRY", "damage_taken": 0.0, "reflect_damage": raw_damage * 1.6 * reflect_mult}
	elif parry_window_timer > 0.0:
		parry_window_timer = 0.0
		combat_event.emit("Semi-Parry! Reduced 70% damage.")
		return {"result": "SEMI_PARRY", "damage_taken": raw_damage * 0.30, "reflect_damage": raw_damage * 0.4 * reflect_mult}
	return {"result": "HIT", "damage_taken": raw_damage, "reflect_damage": 0.0}

func compute_attack_damage(progression: ProgressionSystem, is_headshot: bool = false, skill_mult: float = 1.0) -> float:
	var base := 14.0
	var rarity_mult := 1.0
	var stat_mult := progression.get_melee_damage_multiplier()
	if active_slot == 2 and has_any_weapon():
		var w := get_equipped_weapon()
		base = float(w["dmg"])
		rarity_mult = float(GameCatalog.RARITY_DAMAGE_MULT.get(get_equipped_weapon_rarity(), 1.0))
		stat_mult = progression.get_arcane_damage_multiplier() if w["type"] == "arcane" else progression.get_melee_damage_multiplier()
		if w["type"] == "firearm":
			gun_bloom = minf(1.0, gun_bloom + (0.08 if is_aiming_ads else 0.18))
	elif active_slot == 4:
		base = 34.0 + float(10 - progression.sequence_rank) * 8.0
		stat_mult = progression.get_arcane_damage_multiplier()

	var mod_mult := 1.0
	for m in polarity_mods:
		mod_mult += float(m["dmg_bonus"])

	var headshot_mult := 1.75 if is_headshot else 1.0
	return base * rarity_mult * mod_mult * stat_mult * headshot_mult * skill_mult

func try_trigger_blox_skill(key_name: String, progression: ProgressionSystem) -> Dictionary:
	if float(skill_cooldowns.get(key_name, 0.0)) > 0.0:
		return {"ok": false, "message": "Skill [%s] on cooldown: %.1fs" % [key_name, skill_cooldowns[key_name]]}

	var cd := 4.0 if key_name == "Z" else (7.0 if key_name == "X" else 11.0)
	var mult := 1.6 if key_name == "Z" else (2.2 if key_name == "X" else 3.0)
	var radius := 6.0 if key_name == "Z" else (9.0 if key_name == "X" else 12.0)
	var kb := 10.0 if key_name != "C" else 16.0
	if skill_tree:
		cd *= skill_tree.get_skill_cooldown_mult()
		mult *= skill_tree.get_skill_damage_mult(key_name, active_slot)
		radius *= skill_tree.get_skill_radius_mult(key_name, active_slot)
		kb *= skill_tree.get_skill_knockback_mult(key_name, active_slot)
	var title := ""

	match active_slot:
		1:
			title = {"Z": "Quick Flurry", "X": "Impact Palm", "C": "Ground Slam"}[key_name]
		2:
			title = {"Z": "Precision Strike", "X": "Piercing Surge", "C": "Execution Art"}[key_name]
		3:
			title = {"Z": "Reel Pull", "X": "Zip Slam", "C": "Tether Cyclone"}[key_name]
		4:
			var p := progression.pathway if progression else "Arcane"
			title = {"Z": "%s Bolt" % p, "X": "%s Distortion" % p, "C": "%s Domain Burst" % p}[key_name]

	skill_cooldowns[key_name] = cd
	return {
		"ok": true,
		"name": title,
		"damage": compute_attack_damage(progression, false, mult),
		"radius": radius,
		"knockback": kb
	}

func realistic_forge_weapon(target_weapon_idx: int, forge_heat_0_to_1: float, hammer_timing_0_to_1: float, forge_sweet_bonus: float = 0.0) -> Dictionary:
	if int(materials.get("Iron Ingot", 0)) < 2:
		return {"ok": false, "message": "Need 2 Iron Ingots to forge."}
	materials["Iron Ingot"] -= 2

	var heat_error := absf(forge_heat_0_to_1 - 0.72)
	var timing_error := absf(hammer_timing_0_to_1 - 0.85)
	var score := 1.0 - (heat_error * 1.4 + timing_error * 1.1) + forge_sweet_bonus

	var rarity := GameCatalog.LootRarity.COMMON
	if score >= 0.88:
		rarity = GameCatalog.LootRarity.MYTHIC
	elif score >= 0.74:
		rarity = GameCatalog.LootRarity.LEGENDARY
	elif score >= 0.56:
		rarity = GameCatalog.LootRarity.EPIC
	elif score >= 0.38:
		rarity = GameCatalog.LootRarity.RARE

	var w := acquire_weapon(target_weapon_idx, rarity)
	var msg := "Forged & Acquired %s [%s]! Press [2] to equip." % [w["name"], GameCatalog.RARITY_NAMES[rarity]]
	item_crafted.emit(w["name"], rarity)
	combat_event.emit(msg)
	return {"ok": true, "weapon": w["name"], "rarity": rarity, "message": msg}

func awaken_random_pathway_from_shrine(progression: ProgressionSystem) -> Dictionary:
	## All players spawn without a Pathway. Discovering a Mysterious Shrine on the map
	## randomly bestows one of the 30 Arcane Paths (Sequence 9).
	if progression.pathway == "Unawakened Mortal":
		var pool: Array[String] = []
		for p in GameCatalog.ARCANE_PATHWAYS:
			if p != "Unawakened Mortal":
				pool.append(p)
		var fated: String = pool[randi() % pool.size()]
		progression.awaken_pathway(fated)
		loadout_changed.emit()
		var msg := "FATE SEALED! The Shrine awakened the [%s] Pathway (Sequence 9)! Press [4] to equip." % fated
		combat_event.emit(msg)
		return {"ok": true, "pathway": fated, "message": msg}
	else:
		materials["Astral Essence"] = int(materials.get("Astral Essence", 0)) + 1
		progression.spirituality = progression.max_spirituality
		progression.stats_changed.emit()
		var msg := "Shrine resonated with your [%s] bloodline (+1 Astral Essence, Spirit restored)." % progression.pathway
		combat_event.emit(msg)
		return {"ok": true, "pathway": progression.pathway, "message": msg}

func brew_ritual_cauldron_potion(progression: ProgressionSystem) -> Dictionary:
	if progression.pathway == "Unawakened Mortal":
		return {"ok": false, "message": "You have no Pathway yet! Explore the map and find an Unknown Pathway Shrine [E] first."}
	if int(materials.get("Astral Essence", 0)) < 1 or int(materials.get("Moonlight Herb", 0)) < 1:
		return {"ok": false, "message": "Need 1 Astral Essence + 1 Moonlight Herb."}
	materials["Astral Essence"] -= 1
	materials["Moonlight Herb"] -= 1

	var msg := ""
	if progression.sequence_rank <= 0:
		materials["Spirit Elixir"] = int(materials.get("Spirit Elixir", 0)) + 1
		progression.hp = progression.max_hp
		progression.spirituality = progression.max_spirituality
		msg = "Brewed Sovereign Astral Elixir! (+1 Spirit Elixir, Full HP & Spirit!)"
	else:
		progression.awaken_pathway(progression.pathway)
		msg = "Ritual Potion Digested! Advanced %s to Sequence %d!" % [progression.pathway, progression.sequence_rank]
	if skill_tree and skill_tree.has_ritual_savant():
		progression.alchemy_spirit_bonus += 12.5
		progression.recompute_derived_pools()
		progression.hp = minf(progression.max_hp, progression.hp + ProgressionSystem.BASE_MAX_HP * 0.35)
	progression.stats_changed.emit()
	hunger = minf(100.0, hunger + 20.0)
	hydration = minf(100.0, hydration + 35.0)
	loadout_changed.emit()
	combat_event.emit(msg)
	return {"ok": true, "message": msg}

func buy_weapon_from_merchant(progression: ProgressionSystem, weapon_index: int, price: int = 50) -> Dictionary:
	if progression.gold_pounds < price:
		return {"ok": false, "message": "Need %dg to buy this weapon." % price}
	progression.gold_pounds -= price
	var w := acquire_weapon(weapon_index, GameCatalog.LootRarity.COMMON)
	progression.stats_changed.emit()
	var msg := "Acquired %s (-%dg)! Press [2] to equip." % [w["name"], price]
	combat_event.emit(msg)
	return {"ok": true, "message": msg}

func buy_hook_from_merchant(progression: ProgressionSystem, hook_type: int, price: int = 60) -> Dictionary:
	if progression.gold_pounds < price:
		return {"ok": false, "message": "Need %dg to buy this Grappling Hook." % price}
	progression.gold_pounds -= price
	var spec := acquire_hook(hook_type)
	progression.stats_changed.emit()
	var msg := "Acquired %s (-%dg)! Press [3] to equip." % [spec["name"], price]
	combat_event.emit(msg)
	return {"ok": true, "message": msg}

func buy_merchant_bundle(progression: ProgressionSystem, price: int = 40) -> Dictionary:
	var final_price := price
	if skill_tree and skill_tree.has_method("get_merchant_price_mult"):
		final_price = maxi(1, int(round(float(price) * float(skill_tree.call("get_merchant_price_mult")))))
	if progression.gold_pounds < final_price:
		return {"ok": false, "message": "Need %d Gold Pounds." % final_price}
	progression.gold_pounds -= final_price
	materials["Iron Ingot"] = int(materials.get("Iron Ingot", 0)) + 3
	materials["Moonlight Herb"] = int(materials.get("Moonlight Herb", 0)) + 2
	materials["Astral Essence"] = int(materials.get("Astral Essence", 0)) + 1
	hunger = 100.0
	hydration = 100.0
	progression.stats_changed.emit()
	combat_event.emit("Purchased Supply Bundle (-%dg)." % final_price)
	return {"ok": true, "message": "Supplies restocked (-%dg)!" % final_price}

# === SAVE / LOAD ===
func to_save_dict() -> Dictionary:
	return {
		"active_slot": active_slot,
		"weapons": owned_weapons.duplicate(true), "weapon_pos": equipped_owned_weapon_pos,
		"hooks": owned_hooks.duplicate(), "hook_pos": equipped_owned_hook_pos,
		"materials": materials.duplicate(), "armor": equipped_armor.duplicate(),
		"armors": owned_armors.duplicate(true), "shields": owned_shields.duplicate(), "equipped_shield": equipped_shield, "hunger": hunger, "hydration": hydration
	}

func from_save_dict(d: Dictionary) -> void:
	owned_weapons.clear()
	for w in d.get("weapons", []):
		if w is Dictionary:
			owned_weapons.append({"index": int(w.get("index", 0)), "rarity": int(w.get("rarity", 0))})
	equipped_owned_weapon_pos = clampi(int(d.get("weapon_pos", -1)), -1, owned_weapons.size() - 1)
	owned_hooks.clear()
	for h in d.get("hooks", []):
		owned_hooks.append(int(h))
	equipped_owned_hook_pos = clampi(int(d.get("hook_pos", -1)), -1, owned_hooks.size() - 1)
	var raw_mat = d.get("materials", materials)
	materials = (raw_mat as Dictionary).duplicate() if raw_mat is Dictionary else materials.duplicate()
	var raw_arm = d.get("armor", {})
	equipped_armor = (raw_arm as Dictionary).duplicate() if raw_arm is Dictionary else {}
	owned_armors.clear()
	for a in d.get("armors", []):
		if a is Dictionary:
			owned_armors.append((a as Dictionary).duplicate())
	owned_shields.clear()
	for sh in d.get("shields", []):
		owned_shields.append(String(sh))
	equipped_shield = String(d.get("equipped_shield", ""))
	hunger = float(d.get("hunger", 100.0))
	hydration = float(d.get("hydration", 100.0))
	_last_logged_hunger = int(hunger)
	_last_logged_hydration = int(hydration)
	var saved_slot := int(d.get("active_slot", 1))
	active_slot = saved_slot if saved_slot in [1, 2, 3, 4] else 1
	loadout_changed.emit()

func get_armor_damage_reduction() -> float:
	if equipped_armor.is_empty():
		return 0.0
	return float(equipped_armor.get("def", 0.0))

func sync_armor_bonus(progression: ProgressionSystem) -> void:
	if not progression:
		return
	progression.armor_hp_bonus = float(equipped_armor.get("hp_bonus", 0.0)) if not equipped_armor.is_empty() else 0.0
	progression.recompute_derived_pools()

func equip_armor(armor_idx: int, progression: ProgressionSystem) -> Dictionary:
	var idx := clampi(armor_idx, 0, GameCatalog.ARMORS.size() - 1)
	var arm: Dictionary = GameCatalog.ARMORS[idx].duplicate()
	equipped_armor = arm
	if not owned_armors.any(func(a): return a["name"] == arm["name"]):
		owned_armors.append(arm)
	if progression:
		progression.armor_hp_bonus = float(arm["hp_bonus"])
		progression.recompute_derived_pools()
		progression.hp = minf(progression.max_hp, progression.hp + float(arm["hp_bonus"]))
		progression.stats_changed.emit()
	loadout_changed.emit()
	return arm

func buy_armor_from_merchant(progression: ProgressionSystem, armor_idx: int, price: int) -> Dictionary:
	if progression.gold_pounds < price:
		return {"ok": false, "message": "Need %dg to buy this armor." % price}
	progression.gold_pounds -= price
	var arm := equip_armor(armor_idx, progression)
	progression.stats_changed.emit()
	var msg := "Equipped [%s] (-%dg | %.0f%% DEF, +%d Max HP)!" % [arm["name"], price, float(arm["def"]) * 100.0, int(arm["hp_bonus"])]
	combat_event.emit(msg)
	return {"ok": true, "message": msg}
