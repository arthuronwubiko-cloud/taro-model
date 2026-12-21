class_name CreativeInventoryPanel
extends PanelContainer

## Minecraft-style categorized, searchable Creative Spawn Menu ([E] / [I] in Creative Mode, or /creative).
## Lets players spawn, grant, equip, place, eat, summon, or configure every asset & system in the game.

const UITheme := preload("res://scripts/ui/taros_ui_theme.gd")

const TAB_DEFS: Array[Array] = [
	["all", "Search All"],
	["weapons", "Weapons & Shields"],
	["gear", "Armor & Tools"],
	["materials", "Materials & Ores"],
	["consumables", "Food & Elixirs"],
	["fruits_vehicles", "Fruits & Vehicles"],
	["building", "Build & Stations"],
	["creatures", "Creatures & NPCs"],
	["powers_world", "Powers & World"],
]

var hud: Node = null
var current_tab: String = "all"
var search_query: String = ""
var selected_rarity: int = GameCatalog.LootRarity.MYTHIC
var selected_qty: int = 10
var spawn_level: int = 25
var spawn_shiny: String = ""
var spawn_tamed: bool = false

var _catalog_cache: Array[Dictionary] = []
var _search_edit: LineEdit = null
var _tab_buttons: Dictionary = {}
var _grid: GridContainer = null
var _status_label: Label = null
var _count_label: Label = null
var _rarity_opt: OptionButton = null
var _qty_opt: OptionButton = null
var _lvl_spin: SpinBox = null
var _shiny_opt: OptionButton = null
var _tamed_check: CheckBox = null
var _creature_opts_row: HBoxContainer = null
var _item_opts_row: HBoxContainer = null
var _ui_built: bool = false


func _init() -> void:
	name = "CreativeInventoryPanel"
	visible = false


func setup(hud_ref: Node) -> void:
	hud = hud_ref
	if not _ui_built:
		_build_ui()
		_ui_built = true
	_rebuild_catalog_cache()
	refresh()


func open_panel(initial_tab: String = "") -> void:
	if not _ui_built:
		_build_ui()
		_ui_built = true
	if _catalog_cache.is_empty():
		_rebuild_catalog_cache()
	if not initial_tab.is_empty():
		current_tab = initial_tab
	visible = true
	if _search_edit != null:
		_search_edit.grab_focus()
	refresh()


func close_panel() -> void:
	visible = false


func get_total_catalog_count() -> int:
	if _catalog_cache.is_empty():
		_rebuild_catalog_cache()
	return _catalog_cache.size()


func get_catalog_entries(tab_id: String = "all", query: String = "") -> Array[Dictionary]:
	if _catalog_cache.is_empty():
		_rebuild_catalog_cache()
	var t_low: String = tab_id.strip_edges().to_lower()
	var q_low: String = query.strip_edges().to_lower()
	var out: Array[Dictionary] = []
	for entry: Dictionary in _catalog_cache:
		if t_low != "all" and not t_low.is_empty() and String(entry.get("tab", "")) != t_low:
			continue
		if not q_low.is_empty():
			var hay: String = (String(entry.get("name", "")) + " " + String(entry.get("subtitle", "")) + " " + String(entry.get("kind", ""))).to_lower()
			if not hay.contains(q_low):
				continue
		out.append(entry)
	return out


func _get_sys(prop_name: String) -> Node:
	if hud == null:
		return null
	var val: Variant = hud.get(prop_name)
	if val is Node:
		return val as Node
	if hud.get_parent() != null:
		var by_name: Node = hud.get_parent().get_node_or_null(prop_name)
		if by_name != null:
			return by_name
	return null


func _get_fruit_system() -> Node:
	var n: Node = _get_sys("fruit_power_system")
	if n != null:
		return n
	if hud != null and hud.get_parent() != null:
		return hud.get_parent().get_node_or_null("FruitPowerSystem")
	return null


func _get_job_crafting() -> Node:
	var n: Node = _get_sys("job_crafting")
	if n != null:
		return n
	if hud != null and hud.get_parent() != null:
		return hud.get_parent().get_node_or_null("JobCraftingSystem")
	return null


func _get_food_system() -> Node:
	var n: Node = _get_sys("harvest_food_system")
	if n != null:
		return n
	if hud != null and hud.get("player") != null:
		var p: Node = hud.get("player") as Node
		if p != null and p.get("harvest_food_system") is Node:
			return p.get("harvest_food_system") as Node
	if hud != null and hud.get_parent() != null:
		return hud.get_parent().get_node_or_null("HarvestFoodAndPerfumeSystem")
	return null


func _get_command_system() -> Node:
	var n: Node = _get_sys("command_system")
	if n != null:
		return n
	if hud != null and hud.get_parent() != null:
		return hud.get_parent().get_node_or_null("CommandSystem")
	return null


func _rebuild_catalog_cache() -> void:
	_catalog_cache.clear()
	var seen_mats: Dictionary = {}

	# Weapons (54)
	for i: int in range(GameCatalog.WEAPONS.size()):
		var w: Dictionary = GameCatalog.WEAPONS[i]
		_catalog_cache.append({
			"id": "weapon:%d" % i,
			"tab": "weapons",
			"kind": "weapon",
			"name": String(w.get("name", "Weapon")),
			"subtitle": "%s · DMG %d · Lvl %d" % [String(w.get("type", "melee")).capitalize(), int(w.get("dmg", 10)), int(w.get("lvl", 1))],
			"rarity": clampi(int(w.get("rarity", GameCatalog.LootRarity.RARE)), 0, GameCatalog.RARITY_COLORS.size() - 1),
			"index": i,
			"icon": "power",
		})

	# Shields (23)
	for i: int in range(GameCatalog.SHIELDS.size()):
		var sname: String = String(GameCatalog.SHIELDS[i])
		_catalog_cache.append({
			"id": "shield:%d" % i,
			"tab": "weapons",
			"kind": "shield",
			"name": sname,
			"subtitle": "Shield · Offhand Equip",
			"rarity": GameCatalog.LootRarity.RARE,
			"item_name": sname,
			"icon": "trophy",
		})

	# Armors (14)
	for i: int in range(GameCatalog.ARMORS.size()):
		var a: Dictionary = GameCatalog.ARMORS[i]
		_catalog_cache.append({
			"id": "armor:%d" % i,
			"tab": "gear",
			"kind": "armor",
			"name": String(a.get("name", "Armor")),
			"subtitle": "Armor · DEF %.0f%% · +%d HP" % [float(a.get("def", 0.0)) * 100.0, int(a.get("hp_bonus", 0))],
			"rarity": GameCatalog.LootRarity.EPIC if i >= 8 else GameCatalog.LootRarity.RARE,
			"index": i,
			"icon": "trophy",
		})

	# Grappling Hooks (5)
	for hkey in GameCatalog.GRAPPLING_HOOK_SPECS.keys():
		var hspec: Dictionary = GameCatalog.GRAPPLING_HOOK_SPECS[hkey] as Dictionary
		_catalog_cache.append({
			"id": "hook:%d" % int(hkey),
			"tab": "gear",
			"kind": "hook",
			"name": String(hspec.get("name", "Grappling Hook")),
			"subtitle": "Hook · Pull %.0f" % float(hspec.get("pull", 26.0)),
			"rarity": GameCatalog.LootRarity.EPIC,
			"hook_type": int(hkey),
			"icon": "target",
		})

	# Ammo (8)
	for akey in GameCatalog.AMMO_CATALOG.keys():
		var ad: Dictionary = GameCatalog.AMMO_CATALOG[akey] as Dictionary
		_catalog_cache.append({
			"id": "ammo:%s" % String(akey),
			"tab": "gear",
			"kind": "ammo",
			"name": String(ad.get("name", String(akey).capitalize())),
			"subtitle": "Ammo · Equip & Grant Qty",
			"rarity": GameCatalog.LootRarity.COMMON,
			"ammo_id": String(akey),
			"icon": "target",
		})

	# Utility Gear & Tools
	for tool_def: Array in [
		["gear:torch", "Toggle Handheld Torch", "Utility · Light Source", "power"],
		["gear:banner", "Raise Neutral Banner", "Faction · Lock Standing 1.0x", "star"],
		["gear:polarity_solar", "Serrated Edge Mod", "Weapon Mod · +20% DMG", "power"],
	]:
		_catalog_cache.append({
			"id": String(tool_def[0]),
			"tab": "gear",
			"kind": "utility",
			"name": String(tool_def[1]),
			"subtitle": String(tool_def[2]),
			"rarity": GameCatalog.LootRarity.RARE,
			"icon": String(tool_def[3]),
		})

	# Materials & Drops (all ITEM_BASE_RARITY + Stone Block + crafting ingredients)
	for mkey in GameCatalog.ITEM_BASE_RARITY.keys():
		var mname: String = String(mkey)
		seen_mats[mname] = true
		var is_cons: bool = mname in ["Health Potion", "Spirit Elixir", "Ration Pack", "Purified Water"]
		_catalog_cache.append({
			"id": ("supply:%s" if is_cons else "mat:%s") % mname,
			"tab": "consumables" if is_cons else "materials",
			"kind": "supply" if is_cons else "material",
			"name": mname,
			"subtitle": "Consumable · Use / Grant Qty" if is_cons else "Material · Grant Qty",
			"rarity": int(GameCatalog.ITEM_BASE_RARITY[mkey]),
			"item_name": mname,
			"icon": "information" if is_cons else "star",
		})
	for extra_mat: String in ["Stone Block", "Copper Ore", "Tin Ore", "Iron Ore", "Zinc Ore", "Bronze Ingot", "Brass Ingot", "Steel Ingot", "Glass Pane", "Cogwheel", "Precision Spring", "Leather Strap", "Linen Cloth", "Clay Brick", "Coal"]:
		if not seen_mats.has(extra_mat):
			seen_mats[extra_mat] = true
			_catalog_cache.append({
				"id": "mat:%s" % extra_mat,
				"tab": "materials",
				"kind": "material",
				"name": extra_mat,
				"subtitle": "Crafting Material · Grant Qty",
				"rarity": GameCatalog.LootRarity.COMMON,
				"item_name": extra_mat,
				"icon": "star",
			})

	# HarvestFood & Perfume Catalog (24 foods + 6 perfumes)
	for fkey in HarvestFoodAndPerfumeSystem.FOOD_CATALOG.keys():
		var fd: Dictionary = HarvestFoodAndPerfumeSystem.FOOD_CATALOG[fkey] as Dictionary
		_catalog_cache.append({
			"id": "food:%s" % String(fkey),
			"tab": "consumables",
			"kind": "food",
			"name": String(fd.get("name", String(fkey).replace("_", " ").capitalize())),
			"subtitle": "Food · Instant Eat & Grant",
			"rarity": GameCatalog.LootRarity.RARE,
			"food_id": String(fkey),
			"icon": "information",
		})
	for pkey in HarvestFoodAndPerfumeSystem.PERFUME_CATALOG.keys():
		var pd: Dictionary = HarvestFoodAndPerfumeSystem.PERFUME_CATALOG[pkey] as Dictionary
		_catalog_cache.append({
			"id": "perfume:%s" % String(pkey),
			"tab": "consumables",
			"kind": "perfume",
			"name": String(pd.get("name", String(pkey).replace("_", " ").capitalize())),
			"subtitle": "Perfume · Apply Buff & Grant",
			"rarity": GameCatalog.LootRarity.EPIC,
			"perfume_id": String(pkey),
			"icon": "information",
		})

	# Mystic Fruits (9)
	var fsys: Node = _get_fruit_system()
	if fsys != null and fsys.has_method("get_all_fruit_ids"):
		var fids: Array = fsys.call("get_all_fruit_ids") as Array
		for fid_v in fids:
			var fid: String = String(fid_v)
			var fdata: Dictionary = fsys.call("get_fruit_data", fid) as Dictionary if fsys.has_method("get_fruit_data") else {}
			_catalog_cache.append({
				"id": "fruit:%s" % fid,
				"tab": "fruits_vehicles",
				"kind": "fruit",
				"name": String(fdata.get("name", fid.replace("_", " ").capitalize())),
				"subtitle": "Mystic Fruit · %s · Grant" % String(fdata.get("category", "arcane")).replace("_", " ").capitalize(),
				"rarity": GameCatalog.LootRarity.MYTHIC,
				"fruit_id": fid,
				"icon": "star",
			})
		_catalog_cache.append({
			"id": "fruit_action:max_mastery",
			"tab": "fruits_vehicles",
			"kind": "fruit_max",
			"name": "Max Active Fruit Mastery",
			"subtitle": "Fruit Action · Set Lvl 50 / Tier 5",
			"rarity": GameCatalog.LootRarity.LEGENDARY,
			"icon": "star",
		})

	# Boats (4) & Steam-Car
	for bkey in BoatController.BOAT_TIERS.keys():
		var bd: Dictionary = BoatController.BOAT_TIERS[bkey] as Dictionary
		_catalog_cache.append({
			"id": "boat:%s" % String(bkey),
			"tab": "fruits_vehicles",
			"kind": "boat",
			"name": String(bd.get("name", String(bkey).capitalize())),
			"subtitle": "Ship · Summon at Harbor / Water",
			"rarity": GameCatalog.LootRarity.EPIC,
			"tier_id": String(bkey),
			"icon": "target",
		})
	_catalog_cache.append({
		"id": "vehicle:steam_car",
		"tab": "fruits_vehicles",
		"kind": "steam_car",
		"name": "Victorian Steam-Car",
		"subtitle": "Vehicle · Bring to Player",
		"rarity": GameCatalog.LootRarity.LEGENDARY,
		"icon": "menuList",
	})

	# Workstations (26), Architectural Pieces (25), World Build Pieces (5), Utility
	var jcs: Node = _get_job_crafting()
	if jcs != null:
		if jcs.has_method("get_workstations"):
			var ws_list: Array = jcs.call("get_workstations") as Array
			for ws_v in ws_list:
				var ws: Dictionary = ws_v as Dictionary
				var wsid: String = String(ws.get("id", ""))
				_catalog_cache.append({
					"id": "ws:%s" % wsid,
					"tab": "building",
					"kind": "workstation",
					"name": String(ws.get("name", wsid.replace("_", " ").capitalize())),
					"subtitle": "Workstation · Place Ahead",
					"rarity": GameCatalog.LootRarity.RARE,
					"station_id": wsid,
					"icon": "wrench",
				})
		if jcs.has_method("get_architectural_pieces"):
			var arch_list: Array = jcs.call("get_architectural_pieces") as Array
			for ap_v in arch_list:
				var ap: Dictionary = ap_v as Dictionary
				var apid: String = String(ap.get("id", ""))
				_catalog_cache.append({
					"id": "arch:%s" % apid,
					"tab": "building",
					"kind": "arch_piece",
					"name": String(ap.get("name", apid.replace("_", " ").capitalize())),
					"subtitle": "Architecture · Place Ahead",
					"rarity": GameCatalog.LootRarity.COMMON,
					"piece_id": apid,
					"icon": "wrench",
				})
		if jcs.has_method("get_recipes"):
			var recs: Array = jcs.call("get_recipes", "") as Array
			for r_v in recs:
				var r: Dictionary = r_v as Dictionary
				var out_dict: Dictionary = r.get("outputs", {}) as Dictionary
				for ok_v in out_dict.keys():
					var oname: String = String(ok_v)
					if not seen_mats.has(oname):
						seen_mats[oname] = true
						_catalog_cache.append({
							"id": "mat:%s" % oname,
							"tab": "materials",
							"kind": "material",
							"name": oname,
							"subtitle": "Profession Output · Grant Qty",
							"rarity": GameCatalog.LootRarity.RARE,
							"item_name": oname,
							"icon": "star",
						})
	for bt: String in ["block", "wall", "torch", "bed", "portal"]:
		_catalog_cache.append({
			"id": "build:%s" % bt,
			"tab": "building",
			"kind": "world_build",
			"name": "World %s" % bt.capitalize(),
			"subtitle": "Build Piece · Place Ahead",
			"rarity": GameCatalog.LootRarity.COMMON,
			"build_type": bt,
			"icon": "wrench",
		})
	for f_name: String in ["Water Source", "Lava Flow", "Steam Vent", "Fog Basin", "Brine Pool", "Arcane Well"]:
		_catalog_cache.append({
			"id": "fluid:%s" % f_name.to_lower().replace(" ", "_"),
			"tab": "building",
			"kind": "fluid_hint",
			"name": f_name,
			"subtitle": "Fluid / Terrain Tool · Raise/Dig",
			"rarity": GameCatalog.LootRarity.RARE,
			"fluid_name": f_name,
			"icon": "menuList",
		})
	_catalog_cache.append({
		"id": "build_action:clear",
		"tab": "building",
		"kind": "clear_placed",
		"name": "Remove Nearest Placed",
		"subtitle": "World Edit · Dismantle Within 8m",
		"rarity": GameCatalog.LootRarity.COMMON,
		"icon": "cross",
	})

	# Creatures & Bosses (34)
	for sp_v in EnemyEntity.SPECIES_CATALOG.keys():
		var sp: String = String(sp_v)
		var cfg: Dictionary = EnemyEntity.SPECIES_CATALOG[sp] as Dictionary
		var tier_s: String = String(cfg.get("tier", "Wild"))
		_catalog_cache.append({
			"id": "creature:%s" % sp,
			"tab": "creatures",
			"kind": "creature",
			"name": sp.replace("_", " "),
			"subtitle": "%s · %s" % [tier_s, String(cfg.get("class", "Beast"))],
			"rarity": GameCatalog.LootRarity.MYTHIC if tier_s == "Boss" else (GameCatalog.LootRarity.EPIC if tier_s == "Alpha" else GameCatalog.LootRarity.COMMON),
			"species": sp,
			"icon": "target",
		})

	# NPCs
	var wld: Node = _get_sys("world")
	if wld != null and wld.get("npcs") is Array:
		var npc_arr: Array = wld.get("npcs") as Array
		for npc_v in npc_arr:
			if npc_v is Dictionary:
				var nd: Dictionary = npc_v as Dictionary
				var nid: String = String(nd.get("id", ""))
				_catalog_cache.append({
					"id": "npc:%s" % nid,
					"tab": "creatures",
					"kind": "npc",
					"name": String(nd.get("name", nid)),
					"subtitle": "NPC · Teleport To",
					"rarity": GameCatalog.LootRarity.RARE,
					"npc_id": nid,
					"icon": "menuList",
				})

	# Pathways (30), Sequences (0-9), Races (10), Auras, Quick Actions, Time & Weather
	for pw: String in GameCatalog.ARCANE_PATHWAYS:
		if pw == "Unawakened Mortal":
			continue
		_catalog_cache.append({
			"id": "pathway:%s" % pw,
			"tab": "powers_world",
			"kind": "pathway",
			"name": pw,
			"subtitle": "Pathway · Switch Immediately",
			"rarity": GameCatalog.LootRarity.LEGENDARY,
			"pathway": pw,
			"icon": "star",
		})
	for seq_i: int in range(10):
		_catalog_cache.append({
			"id": "seq:%d" % seq_i,
			"tab": "powers_world",
			"kind": "sequence",
			"name": "Sequence %d" % seq_i,
			"subtitle": "Power Rank · Set Sequence",
			"rarity": GameCatalog.LootRarity.MYTHIC if seq_i == 0 else GameCatalog.LootRarity.EPIC,
			"seq": seq_i,
			"icon": "star",
		})
	for r_v in GameCatalog.RACE_WEIGHTS:
		var rname: String = String((r_v as Dictionary).get("name", "Human"))
		_catalog_cache.append({
			"id": "race:%s" % rname,
			"tab": "powers_world",
			"kind": "race",
			"name": rname,
			"subtitle": "Bloodline Race · Transform",
			"rarity": GameCatalog.LootRarity.EPIC,
			"race": rname,
			"icon": "star",
		})
	for st_i: int in range(6):
		_catalog_cache.append({
			"id": "aura_stage:%d" % st_i,
			"tab": "powers_world",
			"kind": "aura_stage",
			"name": "Aura Stage %d" % st_i,
			"subtitle": "Armament & Observation · Unlock",
			"rarity": GameCatalog.LootRarity.LEGENDARY,
			"stage": st_i,
			"icon": "power",
		})
	for qa: Array in [
		["qa:gold", "+1000 Gold", "Economy · Grant Gold Pounds", "star"],
		["qa:gems", "+10 Race Gems", "Economy · Grant Rare Gems", "star"],
		["qa:xp", "+5000 XP", "Progression · Level Up", "star"],
		["qa:sp", "+10 Skill Points", "Skill Tree · Grant Points", "star"],
		["qa:heal", "Full Heal & Restore", "Vitals · HP / Spirit / Food", "information"],
		["qa:fly", "Toggle Flight", "Movement · Creative Flight", "menuList"],
		["qa:god", "Toggle God Mode", "Survival · Invulnerability", "trophy"],
		["qa:clear_inv", "Clear Inventory", "Creative · Wipe Gear & Mats", "cross"],
		["qa:killall", "Clear Wild Creatures", "World · Reset Wild / Summoned", "cross"],
		["time:dawn", "Time: Dawn (06:00)", "World Time", "menuList"],
		["time:noon", "Time: Noon (12:00)", "World Time", "menuList"],
		["time:dusk", "Time: Dusk (18:30)", "World Time", "menuList"],
		["time:night", "Time: Night (23:00)", "World Time", "menuList"],
		["weather:clear", "Weather: Clear", "World Weather", "menuList"],
		["weather:rain", "Weather: Rain", "World Weather", "menuList"],
		["weather:snow", "Weather: Snow", "World Weather", "menuList"],
		["weather:blood_tempest", "Weather: Blood Tempest", "World Crisis Weather", "power"],
	]:
		_catalog_cache.append({
			"id": String(qa[0]),
			"tab": "powers_world",
			"kind": "quick_action",
			"name": String(qa[1]),
			"subtitle": String(qa[2]),
			"rarity": GameCatalog.LootRarity.RARE,
			"icon": String(qa[3]),
		})


func spawn_entry(entry_id: String, opts: Dictionary = {}) -> Dictionary:
	if _catalog_cache.is_empty():
		_rebuild_catalog_cache()
	var entry: Dictionary = {}
	for e: Dictionary in _catalog_cache:
		if String(e.get("id", "")) == entry_id:
			entry = e
			break
	if entry.is_empty():
		return {"ok": false, "message": "Unknown creative entry: %s" % entry_id}

	var player: PlayerController = hud.get("player") as PlayerController if hud != null else null
	var combat: CombatAndCraftingSystem = hud.get("combat") as CombatAndCraftingSystem if hud != null else null
	var progression: ProgressionSystem = hud.get("progression") as ProgressionSystem if hud != null else null
	var world: WorldManager = hud.get("world") as WorldManager if hud != null else null
	var story: StoryAndFactionSystem = hud.get("story_system") as StoryAndFactionSystem if hud != null else null
	var skill_tree: SkillTreeSystem = hud.get("skill_tree") as SkillTreeSystem if hud != null else null
	var aura_haki: AuraHakiSystem = hud.get("aura_haki") as AuraHakiSystem if hud != null else null
	var cmd_sys: Node = _get_command_system()
	var rarity: int = int(opts.get("rarity", selected_rarity))
	var qty: int = maxi(1, int(opts.get("qty", selected_qty)))
	var kind: String = String(entry.get("kind", ""))
	var msg: String = ""

	match kind:
		"weapon":
			if combat == null:
				return {"ok": false, "message": "Combat unavailable."}
			var w: Dictionary = combat.acquire_weapon(int(entry.get("index", 0)), rarity)
			combat.active_slot = 2
			combat.loadout_changed.emit()
			if player != null and player.has_method("refresh_weapon_visual"):
				player.refresh_weapon_visual()
			if story != null and progression != null:
				story.set_stat_max("weapon", 1, progression)
				story.unlock_achievement("armed_and_ready")
				story.notify("weapon", 1, progression)
			msg = "Spawned %s [%s]!" % [String(w.get("name", "Weapon")), GameCatalog.RARITY_NAMES[clampi(rarity, 0, GameCatalog.RARITY_NAMES.size() - 1)]]
		"shield":
			if combat == null:
				return {"ok": false, "message": "Combat unavailable."}
			var sname: String = String(entry.get("item_name", ""))
			combat.equip_shield(sname)
			msg = "Equipped Shield [%s]!" % sname
		"armor":
			if combat == null or progression == null:
				return {"ok": false, "message": "Combat/Progression unavailable."}
			var arm: Dictionary = combat.equip_armor(int(entry.get("index", 0)), progression)
			msg = "Equipped Armor [%s]!" % String(arm.get("name", "Armor"))
		"hook":
			if combat == null:
				return {"ok": false, "message": "Combat unavailable."}
			var hs: Dictionary = combat.acquire_hook(int(entry.get("hook_type", 0)))
			combat.active_slot = 3
			combat.loadout_changed.emit()
			if story != null:
				story.unlock_achievement("hooked_in")
			msg = "Equipped Hook [%s]!" % String(hs.get("name", "Hook"))
		"ammo":
			var aid: String = String(entry.get("ammo_id", ""))
			if player != null:
				player.equip_ammo(aid)
			if combat != null:
				combat.add_material(String(entry.get("name", aid)), qty)
			msg = "Equipped & Granted %dx %s!" % [qty, String(entry.get("name", aid))]
		"utility":
			if entry_id == "gear:torch" and player != null:
				player.toggle_torch()
				msg = "Toggled Handheld Torch!"
			elif entry_id == "gear:banner" and story != null:
				story.neutral_banner_owned = true
				story.neutral_banner_active = true
				story.unlock_achievement("neutral_envoy")
				msg = "Raised Neutral Banner!"
			elif entry_id == "gear:polarity_solar" and combat != null:
				combat.polarity_mods.append({"name": "Serrated Edge", "polarity": "Solaris", "dmg_bonus": 0.20})
				msg = "Installed Serrated Edge (+20% DMG)!"
		"material":
			if combat == null:
				return {"ok": false, "message": "Combat unavailable."}
			var mname: String = String(entry.get("item_name", ""))
			combat.add_material(mname, qty)
			msg = "Granted %dx %s!" % [qty, mname]
		"supply":
			if combat == null:
				return {"ok": false, "message": "Combat unavailable."}
			var s_item: String = String(entry.get("item_name", ""))
			combat.add_material(s_item, qty)
			combat.consume_supply_item(s_item, progression)
			msg = "Granted %dx & Used 1 %s!" % [qty, s_item]
		"food":
			var fsys_food: Node = _get_food_system()
			var fid_s: String = String(entry.get("food_id", ""))
			if fsys_food != null and fsys_food.has_method("eat_food"):
				fsys_food.call("eat_food", fid_s, progression, combat)
			if combat != null:
				combat.add_material(String(entry.get("name", fid_s)), qty)
			msg = "Granted %dx & Tasted %s!" % [qty, String(entry.get("name", fid_s))]
		"perfume":
			var fsys_p: Node = _get_food_system()
			var pid_s: String = String(entry.get("perfume_id", ""))
			if fsys_p != null and fsys_p.has_method("apply_perfume"):
				fsys_p.call("apply_perfume", pid_s)
			msg = "Applied Perfume [%s]!" % String(entry.get("name", pid_s))
		"fruit":
			var fr_sys: Node = _get_fruit_system()
			if fr_sys == null:
				return {"ok": false, "message": "FruitPowerSystem unavailable."}
			var fr_id: String = String(entry.get("fruit_id", ""))
			fr_sys.call("add_fruit_to_inventory", fr_id, qty)
			msg = "Granted %dx %s!" % [qty, String(entry.get("name", fr_id))]
		"fruit_max":
			var fr_sys2: Node = _get_fruit_system()
			if fr_sys2 != null:
				fr_sys2.set("mastery_level", FruitPowerSystem.MAX_MASTERY_LEVEL)
				fr_sys2.set("ascension_tier", FruitPowerSystem.MAX_ASCENSION_TIER)
				msg = "Set Active Fruit to Mastery 50 / Tier 5!"
			else:
				return {"ok": false, "message": "FruitPowerSystem unavailable."}
		"boat":
			if world == null:
				return {"ok": false, "message": "World unavailable."}
			var btier: String = String(entry.get("tier_id", "skiff"))
			var lvl_b: int = int(progression.level) if progression != null else 99
			var gold_b: int = int(progression.gold_pounds) if progression != null else 99999
			world.summon_player_boat(btier, maxi(lvl_b, 99), maxi(gold_b, 99999))
			msg = "Summoned [%s] at the Harbor Pier!" % String(entry.get("name", btier))
		"steam_car":
			if world == null or player == null:
				return {"ok": false, "message": "World/Player unavailable."}
			var fwd_c: Vector3 = -player.global_transform.basis.z
			var placed_car: bool = false
			for v_dict: Dictionary in world.vehicles:
				if String(v_dict.get("type", "")) == "car" and is_instance_valid(v_dict.get("node", null)):
					var cn: Node3D = v_dict["node"] as Node3D
					cn.global_position = player.global_position + fwd_c * 4.5 + Vector3(0.0, 0.5, 0.0)
					placed_car = true
					break
			msg = "Brought Victorian Steam-Car to your position!" if placed_car else "Steam-Car is in Dawnlight Hub Plaza!"
		"workstation":
			var jcs_w: Node = _get_job_crafting()
			if jcs_w == null or player == null:
				return {"ok": false, "message": "JobCraftingSystem unavailable."}
			var ws_pos: Vector3 = player.global_position + (-player.global_transform.basis.z) * 3.5
			if world != null:
				ws_pos.y = world.get_terrain_height(ws_pos.x, ws_pos.z)
			jcs_w.call("place_workstation", String(entry.get("station_id", "")), ws_pos, player.rotation.y, "player", world, world)
			msg = "Placed workstation [%s] ahead!" % String(entry.get("name", "Station"))
		"arch_piece":
			var jcs_a: Node = _get_job_crafting()
			if jcs_a == null or player == null:
				return {"ok": false, "message": "JobCraftingSystem unavailable."}
			var ap_pos: Vector3 = player.global_position + (-player.global_transform.basis.z) * 4.0
			if world != null:
				ap_pos.y = world.get_terrain_height(ap_pos.x, ap_pos.z)
			jcs_a.call("place_shelter_piece", String(entry.get("piece_id", "")), ap_pos, player.rotation.y, "player", world, world)
			msg = "Placed [%s] ahead!" % String(entry.get("name", "Piece"))
		"world_build":
			if world == null or player == null:
				return {"ok": false, "message": "World/Player unavailable."}
			var bpos: Vector3 = player.global_position + (-player.global_transform.basis.z) * 4.0
			bpos.y = world.get_terrain_height(bpos.x, bpos.z)
			world.place_structure(String(entry.get("build_type", "block")), bpos, player.rotation.y)
			msg = "Placed %s ahead!" % String(entry.get("name", "Block"))
		"fluid_hint":
			if player != null:
				player.toggle_build_mode("dig")
				msg = "Fluid/Terrain Mode [DIG] armed for %s — LMB sculpts!" % String(entry.get("fluid_name", "Terrain"))
		"clear_placed":
			if world != null and player != null:
				var rem: Dictionary = world.remove_nearest_placed_structure(player.global_position, 8.0)
				msg = "Removed nearest placed structure!" if bool(rem.get("ok", false)) else "No placed structure within 8m."
		"creature":
			if world == null or player == null:
				return {"ok": false, "message": "World/Player unavailable."}
			var sp_n: String = String(entry.get("species", "Thorn_Raptor"))
			var lvl_n: int = clampi(int(opts.get("level", spawn_level)), 1, 150)
			var sh_n: String = String(opts.get("shiny", spawn_shiny))
			var tm_n: bool = bool(opts.get("tamed", spawn_tamed))
			var f_dir: Vector3 = -player.global_transform.basis.z.normalized()
			var spos: Vector3 = player.global_position + f_dir * 8.0
			spos.y = world.get_terrain_height(spos.x, spos.z) + 1.5
			var enemy := EnemyEntity.new()
			enemy.name = "CreativeSpawn_%s_%d" % [sp_n, Time.get_ticks_usec() % 99999]
			var host: Node = world.get_parent() if world.get_parent() != null else self
			host.add_child(enemy)
			enemy.setup_species(sp_n, lvl_n, spos, player, progression)
			if not sh_n.is_empty():
				enemy.apply_shiny_variant(sh_n)
			if tm_n:
				enemy.tame_creature()
			if cmd_sys != null:
				var hook_v: Variant = cmd_sys.get("enemy_spawn_hook")
				if hook_v is Callable and (hook_v as Callable).is_valid():
					(hook_v as Callable).call(enemy, sp_n)
			msg = "Spawned %s%s%s (Lvl %d)!" % ["[TAMED] " if tm_n else "", ("[SHINY %s] " % sh_n) if not sh_n.is_empty() else "", sp_n.replace("_", " "), lvl_n]
		"npc":
			if world == null or player == null:
				return {"ok": false, "message": "World/Player unavailable."}
			var target_nid: String = String(entry.get("npc_id", ""))
			for nv in world.npcs:
				if nv is Dictionary and String((nv as Dictionary).get("id", "")) == target_nid:
					var np: Vector3 = (nv as Dictionary).get("pos", Vector3.ZERO) as Vector3
					player.global_position = np + Vector3(0.0, 1.0, 2.2)
					world.update_chunks_around(player.global_position)
					msg = "Teleported to %s!" % String((nv as Dictionary).get("name", target_nid))
					break
		"pathway":
			var pw_name: String = String(entry.get("pathway", ""))
			if progression != null:
				progression.pathway = pw_name
				if progression.sequence_rank >= 10:
					progression.sequence_rank = 9
				progression.recompute_derived_pools()
				progression.spirituality = progression.max_spirituality
				if combat != null:
					combat.loadout_changed.emit()
				progression.stats_changed.emit()
				msg = "Pathway set to [%s] (Seq %d)!" % [pw_name, progression.sequence_rank]
		"sequence":
			var sq: int = clampi(int(entry.get("seq", 9)), 0, 9)
			if progression != null:
				progression.sequence_rank = sq
				progression.recompute_derived_pools()
				progression.spirituality = progression.max_spirituality
				if combat != null:
					combat.loadout_changed.emit()
				progression.stats_changed.emit()
				msg = "Sequence set to Seq %d!" % sq
		"race":
			var r_name: String = String(entry.get("race", "Human"))
			if progression != null:
				progression.race_name = r_name
				progression.sync_race_bonuses(r_name)
				var rac: Node = hud.get("racial") as Node if hud != null else null
				if rac != null and rac.has_method("set_character_race"):
					rac.call("set_character_race", r_name)
				if player != null:
					player.update_race_appearance(r_name)
				progression.stats_changed.emit()
				msg = "Transformed into [%s]!" % r_name
		"aura_stage":
			var stg: int = clampi(int(entry.get("stage", 0)), 0, 5)
			if aura_haki != null and progression != null:
				aura_haki.unlock_armament(progression, true)
				aura_haki.unlock_observation(progression, true)
				aura_haki.armament_active = true
				aura_haki.armament_stage = stg
				aura_haki.armament_xp = AuraHakiSystem.ARMAMENT_STAGE_THRESHOLDS[stg]
				aura_haki.armament_stage_changed.emit(stg)
				msg = "Auras unlocked & Armament set to Stage %d!" % stg
		"quick_action":
			msg = _run_quick_action(entry_id, player, combat, progression, skill_tree, cmd_sys)

	_set_status(msg)
	return {"ok": true, "message": msg, "entry_id": entry_id}


func _run_quick_action(aid: String, player: PlayerController, combat: CombatAndCraftingSystem, progression: ProgressionSystem, skill_tree: SkillTreeSystem, cmd_sys: Node) -> String:
	match aid:
		"qa:gold":
			if progression != null:
				progression.gold_pounds += 1000
				progression.stats_changed.emit()
			return "Granted +1000 Gold!"
		"qa:gems":
			if progression != null:
				progression.race_gems += 10
				progression.stats_changed.emit()
			return "Granted +10 Race Gems!"
		"qa:xp":
			if progression != null:
				progression.add_xp(5000)
			return "Granted +5000 XP!"
		"qa:sp":
			if skill_tree != null:
				skill_tree.grant_skill_points(10)
			return "Granted +10 Skill Points!"
		"qa:heal":
			if progression != null:
				progression.hp = progression.max_hp
				progression.stamina = progression.max_stamina
				progression.spirituality = progression.max_spirituality
				progression.stats_changed.emit()
			if combat != null:
				combat.hunger = 100.0
				combat.hydration = 100.0
				combat.survival_changed.emit()
			return "Full HP, Stamina, Spirit & Survival restored!"
		"qa:fly":
			if player != null:
				player.is_flying = not player.is_flying
				return "Creative Flight: %s" % ("ON" if player.is_flying else "OFF")
		"qa:god":
			if player != null:
				player.god_mode = not player.god_mode
				return "God Mode: %s" % ("ON" if player.god_mode else "OFF")
		"qa:clear_inv":
			if combat != null:
				combat.clear_inventory()
			return "Cleared Inventory!"
		"qa:killall":
			if cmd_sys != null and cmd_sys.has_method("execute_command"):
				return String(cmd_sys.call("execute_command", "/killall"))
		"time:dawn", "time:noon", "time:dusk", "time:night":
			if cmd_sys != null and cmd_sys.has_method("execute_command"):
				return String(cmd_sys.call("execute_command", "/time " + aid.substr(5)))
		"weather:clear", "weather:rain", "weather:snow", "weather:blood_tempest":
			if cmd_sys != null and cmd_sys.has_method("execute_command"):
				return String(cmd_sys.call("execute_command", "/weather " + aid.substr(8)))
	return "Action executed."


func _set_status(msg: String) -> void:
	if _status_label != null:
		_status_label.text = msg
	if hud != null and hud.has_method("push_log"):
		hud.call("push_log", msg)


func _build_ui() -> void:
	set_anchors_preset(Control.PRESET_CENTER)
	offset_left = -520.0
	offset_right = 520.0
	offset_top = -325.0
	offset_bottom = 325.0
	UITheme.style_panel(self, true, UITheme.COLOR_BRASS, true, 12, 12)

	var root := VBoxContainer.new()
	root.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_theme_constant_override("separation", 8)
	add_child(root)

	# Header
	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 10)
	var title := Label.new()
	title.text = "CREATIVE SPAWN MENU"
	UITheme.apply_display_font(title, 18, UITheme.COLOR_BRASS_BRIGHT)
	hdr.add_child(title)
	_count_label = Label.new()
	_count_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_count_label.add_theme_color_override("font_color", UITheme.COLOR_TEXT_SECONDARY)
	hdr.add_child(_count_label)
	var close_btn := Button.new()
	close_btn.text = "Close [E / Esc]"
	UITheme.style_button(close_btn, "danger", true, 118.0)
	close_btn.pressed.connect(func():
		if hud != null and hud.has_method("_close_all_panels"):
			hud.call("_close_all_panels")
		else:
			close_panel()
	)
	hdr.add_child(close_btn)
	root.add_child(hdr)

	# Search & context options
	var ctrl_row := HBoxContainer.new()
	ctrl_row.add_theme_constant_override("separation", 8)
	_search_edit = LineEdit.new()
	_search_edit.placeholder_text = "Search weapons, shields, ores, foods, fruits, stations, creatures, pathways..."
	_search_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_search_edit.text_changed.connect(func(txt: String):
		search_query = txt
		_populate_grid()
	)
	ctrl_row.add_child(_search_edit)

	_item_opts_row = HBoxContainer.new()
	_item_opts_row.add_theme_constant_override("separation", 6)
	_rarity_opt = OptionButton.new()
	for r_i: int in range(GameCatalog.RARITY_NAMES.size()):
		_rarity_opt.add_item("Rarity: " + String(GameCatalog.RARITY_NAMES[r_i]))
	_rarity_opt.selected = selected_rarity
	_rarity_opt.item_selected.connect(func(idx: int): selected_rarity = idx)
	_item_opts_row.add_child(_rarity_opt)

	_qty_opt = OptionButton.new()
	for q_val: int in [1, 10, 64]:
		_qty_opt.add_item("Qty: %d" % q_val)
	_qty_opt.selected = 1
	_qty_opt.item_selected.connect(func(idx: int):
		var vals: Array[int] = [1, 10, 64]
		selected_qty = vals[clampi(idx, 0, 2)]
	)
	_item_opts_row.add_child(_qty_opt)
	ctrl_row.add_child(_item_opts_row)

	_creature_opts_row = HBoxContainer.new()
	_creature_opts_row.add_theme_constant_override("separation", 6)
	var lvl_lbl := Label.new()
	lvl_lbl.text = "Lvl:"
	_creature_opts_row.add_child(lvl_lbl)
	_lvl_spin = SpinBox.new()
	_lvl_spin.min_value = 1
	_lvl_spin.max_value = 150
	_lvl_spin.value = spawn_level
	_lvl_spin.value_changed.connect(func(v: float): spawn_level = int(v))
	_creature_opts_row.add_child(_lvl_spin)
	_shiny_opt = OptionButton.new()
	_shiny_opt.add_item("Normal")
	_shiny_opt.set_item_metadata(0, "")
	var s_idx: int = 1
	for sk in EnemyEntity.SHINY_VARIANTS.keys():
		_shiny_opt.add_item("Shiny: " + String(sk))
		_shiny_opt.set_item_metadata(s_idx, String(sk))
		s_idx += 1
	_shiny_opt.item_selected.connect(func(idx: int): spawn_shiny = String(_shiny_opt.get_item_metadata(idx)))
	_creature_opts_row.add_child(_shiny_opt)
	_tamed_check = CheckBox.new()
	_tamed_check.text = "Tamed"
	_tamed_check.toggled.connect(func(on: bool): spawn_tamed = on)
	_creature_opts_row.add_child(_tamed_check)
	ctrl_row.add_child(_creature_opts_row)
	root.add_child(ctrl_row)

	# 9 Tabs
	var tabs_row := HFlowContainer.new()
	tabs_row.add_theme_constant_override("h_separation", 4)
	tabs_row.add_theme_constant_override("v_separation", 4)
	_tab_buttons.clear()
	for pair: Array in TAB_DEFS:
		var tid: String = String(pair[0])
		var btn := Button.new()
		btn.text = String(pair[1])
		var cap_tid: String = tid
		btn.pressed.connect(func():
			current_tab = cap_tid
			refresh()
		)
		tabs_row.add_child(btn)
		_tab_buttons[tid] = btn
	root.add_child(tabs_row)

	# Scrollable card grid
	var sc := ScrollContainer.new()
	sc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_grid = GridContainer.new()
	_grid.columns = 4
	_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_grid.add_theme_constant_override("h_separation", 8)
	_grid.add_theme_constant_override("v_separation", 8)
	sc.add_child(_grid)
	root.add_child(sc)

	# Footer status
	_status_label = Label.new()
	_status_label.text = "Click any card to spawn, grant, equip, place, or transform."
	_status_label.add_theme_color_override("font_color", UITheme.COLOR_BRASS_BRIGHT)
	root.add_child(_status_label)


func refresh() -> void:
	if not _ui_built:
		return
	for pair: Array in TAB_DEFS:
		var tid: String = String(pair[0])
		var btn: Button = _tab_buttons.get(tid, null) as Button
		if btn != null:
			UITheme.style_pill(btn, UITheme.COLOR_BRASS, UITheme.COLOR_SLATE, true, tid == current_tab, 6)
	if _creature_opts_row != null:
		_creature_opts_row.visible = (current_tab == "creatures" or current_tab == "all")
	if _item_opts_row != null:
		_item_opts_row.visible = (current_tab != "powers_world")
	_populate_grid()


func _populate_grid() -> void:
	if _grid == null:
		return
	for c in _grid.get_children():
		_grid.remove_child(c)
		c.queue_free()
	var entries: Array[Dictionary] = get_catalog_entries(current_tab, search_query)
	if _count_label != null:
		_count_label.text = "%d shown · %d total items & spawns" % [entries.size(), _catalog_cache.size()]
	var cap: int = mini(entries.size(), 180)
	for i: int in range(cap):
		var e: Dictionary = entries[i]
		var r_idx: int = clampi(int(e.get("rarity", 0)), 0, GameCatalog.RARITY_COLORS.size() - 1)
		var r_col: Color = GameCatalog.RARITY_COLORS[r_idx]
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(236.0, 56.0)
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.clip_text = true
		btn.text = "%s\n%s" % [String(e.get("name", "")), String(e.get("subtitle", ""))]
		var sb: StyleBoxFlat = UITheme.make_panel_style(Color(0.11, 0.13, 0.19, 0.96), r_col, 1, UITheme.RADIUS_SM, 8, 6)
		btn.add_theme_stylebox_override("normal", sb)
		var sb_hov: StyleBoxFlat = UITheme.make_panel_style(Color(0.18, 0.21, 0.30, 0.98), UITheme.COLOR_BRASS_BRIGHT, 2, UITheme.RADIUS_SM, 8, 6)
		btn.add_theme_stylebox_override("hover", sb_hov)
		btn.add_theme_color_override("font_color", UITheme.COLOR_PARCHMENT)
		btn.add_theme_font_size_override("font_size", 11)
		UITheme.apply_button_icon(btn, String(e.get("icon", "star")), 16)
		var cap_id: String = String(e.get("id", ""))
		btn.pressed.connect(func(): spawn_entry(cap_id))
		_grid.add_child(btn)
