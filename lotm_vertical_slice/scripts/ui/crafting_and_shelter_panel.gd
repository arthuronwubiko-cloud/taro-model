class_name CraftingAndShelterPanel
extends PanelContainer

## ARK-Inspired Crafting, Workstation Internal Storage, Modular Shelter Building,
## Modular Smeltery Forging, Create Kinetics & Arcane Flux Engineering, and HarvestCraft Kitchen & Perfumes UI.
## Styled in Victorian-occult obsidian/brass/parchment via TarosUITheme (Cinzel + Lato).
## ZERO level locks: every recipe is craftable at Level 1+ if materials are present.

signal closed()
signal request_place_carried_station(index: int)
signal request_place_shelter_piece(piece_id: String)
signal request_lift_station(station_uid: String)
signal modular_weapon_forged(weapon: Dictionary)
signal food_eaten_ui(food_id: String, result: Dictionary)
signal perfume_applied_ui(perfume_id: String, result: Dictionary)

const CATEGORIES := [
	{"id": "all", "label": "All"},
	{"id": "workstations", "label": "Workstations"},
	{"id": "shelter", "label": "Shelter"},
	{"id": "job_houses", "label": "Job Houses"},
	{"id": "gear", "label": "Gear"},
	{"id": "ship_parts", "label": "Ship Parts"},
	{"id": "charms", "label": "Charms"},
	{"id": "consumables", "label": "Elixirs"},
	{"id": "smeltery", "label": "Smeltery"},
	{"id": "create_flux", "label": "Create & Flux"},
	{"id": "kitchen_perfumes", "label": "Kitchen & Perfumes"},
]

const SMELTERY_ORES := ["iron", "copper", "tin", "obsidian", "astral_steel", "dragonbone", "gold", "silver", "soul_amber"]
const SMELTERY_WEAPONS := ["sword", "spear", "greatsword", "battleaxe", "warhammer", "bow", "staff", "claws"]
const SMELTERY_HEAD_MATS := ["iron", "copper", "tin", "obsidian", "astral_steel", "dragonbone", "arcane_bronze", "obsidian_steel", "astral_electrum", "sovereign_taros_alloy"]
const SMELTERY_HANDLE_MATS := ["hardwood", "woven_silk", "iron", "copper", "obsidian", "dragonbone", "arcane_bronze", "obsidian_steel"]

var job_crafting: JobCraftingSystem = null
var smeltery_system: ModularSmelteryForgingSystem = null
var kinetics_system: CreateKineticsSystem = null
var thermo_system: ThermodynamicsAndFluxSystem = null
var water_flow_system: WaterFlowSystem = null
var harvest_system: HarvestFoodAndPerfumeSystem = null
var progression_ref: Node = null
var combat_ref: Node = null
var player_pos_provider: Callable = Callable()

var active_station_uid: String = ""
var active_category: String = "all"
var use_infused_shard: bool = false
var search_query: String = ""

var forged_weapons: Array[Dictionary] = []
var last_forged_weapon: Dictionary = {}
var _selected_weapon_type: String = "sword"
var _selected_head_mat: String = "iron"
var _selected_handle_mat: String = "hardwood"
var _kinetics_counter: int = 0
var _ac_counter: int = 0
var _pool_counter: int = 0

class InventoryItemRow:
	extends HBoxContainer

	var material_id: String = ""
	var quantity: int = 0
	var source_container: String = "player" # "player" or "station"
	var panel_ref: CraftingAndShelterPanel = null

	func _init(p_mat: String = "", p_qty: int = 0, p_source: String = "player", p_panel: CraftingAndShelterPanel = null) -> void:
		material_id = p_mat
		quantity = p_qty
		source_container = p_source
		panel_ref = p_panel
		mouse_filter = Control.MOUSE_FILTER_STOP
		tooltip_text = "Drag to transfer %s between Bag & Workstation" % p_mat

	func _get_drag_data(_at_position: Vector2) -> Variant:
		if material_id.is_empty() or quantity <= 0:
			return null
		var payload: Dictionary = {
			"type": "taros_inv_item",
			"material_id": material_id,
			"quantity": quantity,
			"transfer_qty": 1,
			"source": source_container,
		}
		if is_inside_tree() and DisplayServer.get_name().to_lower() != "headless":
			var preview := PanelContainer.new()
			TarosUITheme.style_panel(preview, true, TarosUITheme.COLOR_BRASS_BRIGHT, false, 8, 4)
			var plbl := Label.new()
			plbl.text = "%s x%d" % [material_id, quantity]
			TarosUITheme.apply_bold_font(plbl, 12, TarosUITheme.COLOR_BRASS_BRIGHT)
			preview.add_child(plbl)
			set_drag_preview(preview)
		return payload

	func _can_drop_data(_at_position: Vector2, data: Variant) -> bool:
		if panel_ref == null or not (data is Dictionary):
			return false
		return panel_ref.can_accept_inventory_drop(data as Dictionary, source_container)

	func _drop_data(_at_position: Vector2, data: Variant) -> void:
		if panel_ref == null or not (data is Dictionary):
			return
		panel_ref.handle_inventory_drop(data as Dictionary, source_container)


class InventoryDropZone:
	extends VBoxContainer

	var target_container: String = "player"
	var panel_ref: CraftingAndShelterPanel = null

	func _init(p_target: String = "player", p_panel: CraftingAndShelterPanel = null) -> void:
		target_container = p_target
		panel_ref = p_panel
		mouse_filter = Control.MOUSE_FILTER_PASS

	func _can_drop_data(_at_position: Vector2, data: Variant) -> bool:
		if panel_ref == null or not (data is Dictionary):
			return false
		return panel_ref.can_accept_inventory_drop(data as Dictionary, target_container)

	func _drop_data(_at_position: Vector2, data: Variant) -> void:
		if panel_ref == null or not (data is Dictionary):
			return
		panel_ref.handle_inventory_drop(data as Dictionary, target_container)


var _title_lbl: Label
var _job_lbl: Label
var _rep_lbl: Label
var _station_lbl: Label
var _status_lbl: Label
var _shard_check: CheckButton
var _search_edit: LineEdit
var _tab_buttons: Dictionary = {}
var _recipe_list: VBoxContainer
var _left_panel_title: Label
var _player_inv_list: InventoryDropZone
var _station_inv_list: InventoryDropZone
var _station_inv_header: Label
var _sort_inv_btn: Button
var _lift_btn: Button
var _place_station_btn: Button
var _place_shelter_btn: Button
var inventory_sort_mode: String = "az" # "az" or "qty"
var _built: bool = false


func _ready() -> void:
	_build_ui()



func bind_system(system: JobCraftingSystem) -> void:
	job_crafting = system
	if job_crafting != null:
		if not job_crafting.station_inventory_changed.is_connected(_on_data_changed):
			job_crafting.station_inventory_changed.connect(_on_data_changed)
		if not job_crafting.item_crafted.is_connected(_on_item_crafted):
			job_crafting.item_crafted.connect(_on_item_crafted)
		if not job_crafting.reputation_changed.is_connected(_on_reputation_changed):
			job_crafting.reputation_changed.connect(_on_reputation_changed)
	if _built:
		refresh()


func bind_extended_systems(
	p_smeltery: ModularSmelteryForgingSystem = null,
	p_kinetics: CreateKineticsSystem = null,
	p_thermo: ThermodynamicsAndFluxSystem = null,
	p_water: WaterFlowSystem = null,
	p_harvest: HarvestFoodAndPerfumeSystem = null,
	p_progression: Node = null,
	p_combat: Node = null
) -> void:
	if p_smeltery != null:
		smeltery_system = p_smeltery
	if p_kinetics != null:
		kinetics_system = p_kinetics
	if p_thermo != null:
		thermo_system = p_thermo
	if p_water != null:
		water_flow_system = p_water
	if p_harvest != null:
		harvest_system = p_harvest
	if p_progression != null:
		progression_ref = p_progression
	if p_combat != null:
		combat_ref = p_combat
	if _built and visible:
		refresh()


func _is_reduced_motion() -> bool:
	var p: Node = get_parent()
	if p != null and "settings_system" in p:
		var ss: Variant = p.get("settings_system")
		if ss != null and "reduced_motion" in ss:
			return bool(ss.get("reduced_motion"))
	return false


func open_for_station(station_uid: String = "") -> void:
	if not _built:
		_build_ui()
	active_station_uid = station_uid
	refresh()
	TarosUITheme.animate_modal_open(self, _is_reduced_motion())
	TarosUITheme.focus_first_interactive(self)


func _resolve_tab_id(tab_name: String) -> String:
	var raw: String = tab_name.strip_edges().to_lower()
	if raw.is_empty():
		return "all"
	for cat in CATEGORIES:
		var cid: String = String(cat["id"]).to_lower()
		var clbl: String = String(cat["label"]).to_lower()
		if raw == cid or raw == clbl:
			return String(cat["id"])
	if raw.contains("smelt") or raw.contains("forge"):
		return "smeltery"
	if raw.contains("create") or raw.contains("flux") or raw.contains("kinetic") or raw.contains("mill"):
		return "create_flux"
	if raw.contains("kitchen") or raw.contains("perfume") or raw.contains("cook") or raw.contains("hearth"):
		return "kitchen_perfumes"
	if raw.contains("elixir") or raw.contains("consum"):
		return "consumables"
	return "all"


func open_to_tab(tab_name: String, station_uid: String = "") -> void:
	if not _built:
		_build_ui()
	active_station_uid = station_uid
	select_tab(_resolve_tab_id(tab_name))
	TarosUITheme.animate_modal_open(self, _is_reduced_motion())
	TarosUITheme.focus_first_interactive(self)


func select_tab(tab_id: String) -> void:
	if not _built:
		_build_ui()
	active_category = tab_id
	for k in _tab_buttons.keys():
		(_tab_buttons[k] as Button).button_pressed = (String(k) == tab_id)
	refresh()


func get_tab_button(tab_id: String) -> Button:
	return _tab_buttons.get(tab_id, null) as Button


func close_panel() -> void:
	TarosUITheme.animate_modal_close(self, _is_reduced_motion())
	closed.emit()


func toggle_inventory_sort() -> String:
	inventory_sort_mode = "qty" if inventory_sort_mode == "az" else "az"
	if _sort_inv_btn != null:
		_sort_inv_btn.text = "Sort: Qty" if inventory_sort_mode == "qty" else "Sort: A-Z"
	refresh()
	return inventory_sort_mode


func get_sorted_player_material_keys() -> Array[String]:
	var out: Array[String] = []
	if job_crafting == null:
		return out
	var bag: Dictionary = job_crafting.get_player_materials_snapshot()
	for k in bag.keys():
		if int(bag[k]) > 0:
			out.append(String(k))
	if inventory_sort_mode == "qty":
		out.sort_custom(func(a: String, b: String) -> bool:
			var qa: int = int(bag.get(a, 0))
			var qb: int = int(bag.get(b, 0))
			if qa != qb:
				return qa > qb
			return a.nocasecmp_to(b) < 0
		)
	else:
		out.sort_custom(func(a: String, b: String) -> bool:
			return a.nocasecmp_to(b) < 0
		)
	return out


func can_accept_inventory_drop(payload: Dictionary, target_container: String) -> bool:
	if String(payload.get("type", "")) != "taros_inv_item":
		return false
	var mat_id: String = String(payload.get("material_id", ""))
	var src: String = String(payload.get("source", ""))
	if mat_id.is_empty() or src.is_empty() or src == target_container:
		return false
	if job_crafting == null or active_station_uid.is_empty():
		return false
	return (src == "player" and target_container == "station") or (src == "station" and target_container == "player")


func handle_inventory_drop(payload: Dictionary, target_container: String) -> bool:
	if not can_accept_inventory_drop(payload, target_container):
		return false
	var mat_id: String = String(payload.get("material_id", ""))
	var src: String = String(payload.get("source", ""))
	var qty: int = clampi(int(payload.get("transfer_qty", 1)), 1, maxi(1, int(payload.get("quantity", 1))))
	var ok: bool = false
	if src == "player" and target_container == "station":
		ok = job_crafting.deposit_to_station(active_station_uid, mat_id, qty)
		if ok:
			_set_status("Deposited %dx %s into Workstation." % [qty, mat_id], TarosUITheme.COLOR_CYAN)
	elif src == "station" and target_container == "player":
		ok = job_crafting.withdraw_from_station(active_station_uid, mat_id, qty)
		if ok:
			_set_status("Withdrew %dx %s to Player Bag." % [qty, mat_id], TarosUITheme.COLOR_EMERALD)
	if ok:
		refresh()
	return ok



func _set_status(msg: String, col: Color) -> void:
	if _status_lbl != null:
		_status_lbl.text = msg
		_status_lbl.add_theme_color_override("font_color", col)


func _on_data_changed(_uid: String = "") -> void:
	if visible:
		refresh()


func _on_item_crafted(_rid: String, _qtier: int, qname: String, _sid: String) -> void:
	_set_status("Crafted [%s] successfully!" % qname, TarosUITheme.COLOR_EMERALD)
	if visible:
		refresh()


func _on_reputation_changed(_new_rep: float, delta: float, reason: String) -> void:
	_set_status("%s (Rep %+.0f)" % [reason, delta], TarosUITheme.COLOR_CRIMSON_BRIGHT if delta < 0.0 else TarosUITheme.COLOR_EMERALD)
	if visible:
		refresh()


func _get_player_pos() -> Vector3:
	if player_pos_provider.is_valid():
		var v: Variant = player_pos_provider.call()
		if v is Vector3:
			return v as Vector3
	return Vector3.ZERO


func _get_active_job_id() -> String:
	if job_crafting != null:
		return String(job_crafting.selected_job_id)
	return "blacksmith"


func _get_active_job_level() -> int:
	if job_crafting != null:
		return maxi(1, job_crafting.get_job_mastery_level())
	return 1


# ---------------------------------------------------------------------------
# Public Interactive Callbacks (used by UI buttons & automated tests)
# ---------------------------------------------------------------------------

func ui_add_smeltery_fuel(fuel_type: String, units: float = 1.0) -> Dictionary:
	if smeltery_system == null:
		return {"ok": false, "reason": "no_smeltery_system"}
	var res: Dictionary = smeltery_system.add_fuel(fuel_type, units)
	if bool(res.get("ok", false)):
		_set_status("Fueled Smeltery (%s): %.0f°C · %.0f mB fuel" % [
			fuel_type.capitalize(),
			float(res.get("smeltery_temp_c", smeltery_system.get_smeltery_temp_c())),
			float(res.get("fuel_mb", 0.0))
		], TarosUITheme.COLOR_BRASS_BRIGHT)
	else:
		_set_status("Fuel failed: %s" % String(res.get("reason", "error")), TarosUITheme.COLOR_CRIMSON_BRIGHT)
	refresh()
	return res


func ui_melt_ore(material_id: String, count: int = 1) -> Dictionary:
	if smeltery_system == null:
		return {"ok": false, "reason": "no_smeltery_system"}
	var res: Dictionary = smeltery_system.melt_item(material_id, "ore", count)
	if bool(res.get("ok", false)):
		_set_status("Melted %dx %s Ore (2x yield) -> +%d mB (Total %d mB)" % [
			count, material_id.capitalize(), int(res.get("added_mb", 0)), int(res.get("total_mb", 0))
		], TarosUITheme.COLOR_EMERALD)
	else:
		var reason: String = String(res.get("reason", "error"))
		if reason == "insufficient_heat":
			_set_status("Too cold for %s (need %.0f°C — add Coal/Lava/Oil!)" % [
				material_id.capitalize(), float(res.get("required_temp_c", 800.0))
			], TarosUITheme.COLOR_CRIMSON_BRIGHT)
		elif reason == "insufficient_fuel":
			_set_status("Out of fuel! Add Coal, Taros Oil, or Lava first.", TarosUITheme.COLOR_CRIMSON_BRIGHT)
		else:
			_set_status("Melt failed: %s" % reason, TarosUITheme.COLOR_CRIMSON_BRIGHT)
	refresh()
	return res


func ui_mix_alloys() -> Dictionary:
	if smeltery_system == null:
		return {"ok": false, "reason": "no_smeltery_system"}
	var res: Dictionary = smeltery_system.mix_alloys(_get_active_job_id())
	var produced: Dictionary = res.get("produced", {}) as Dictionary
	if not produced.is_empty():
		var parts: PackedStringArray = PackedStringArray()
		for aid in produced.keys():
			parts.append("%s +%d mB" % [String(aid).capitalize(), int(produced[aid])])
		_set_status("Alloyed: %s" % ", ".join(parts), TarosUITheme.COLOR_CYAN)
	else:
		_set_status("No alloy ratios met in molten tanks (check heat & molten metals).", TarosUITheme.COLOR_TEXT_SECONDARY)
	refresh()
	return res


func ui_forge_modular_weapon(
	weapon_type: String = "",
	head_mat: String = "",
	handle_mat: String = "",
	rng_seed: int = -1
) -> Dictionary:
	if smeltery_system == null:
		return {"ok": false, "reason": "no_smeltery_system"}
	var wtype: String = weapon_type if not weapon_type.is_empty() else _selected_weapon_type
	var hmat: String = head_mat if not head_mat.is_empty() else _selected_head_mat
	var gmat: String = handle_mat if not handle_mat.is_empty() else _selected_handle_mat
	if not ModularSmelteryForgingSystem.WEAPON_BLUEPRINTS.has(wtype):
		return {"ok": false, "reason": "unknown_weapon_type"}
	var bp: Dictionary = ModularSmelteryForgingSystem.WEAPON_BLUEPRINTS[wtype] as Dictionary
	var head_part_type: String = String(bp["head"])
	var conn_part_type: String = String(bp["connector"])
	var handle_part_type: String = String(bp["handle"])

	var head_spec: Dictionary = ModularSmelteryForgingSystem.MATERIALS.get(hmat, {}) as Dictionary
	var use_tank_head: bool = bool(head_spec.get("meltable", false))
	var head_part: Dictionary = smeltery_system.cast_part(head_part_type, hmat, use_tank_head)
	if not bool(head_part.get("ok", false)):
		_set_status("Need %d mB molten %s to cast %s (have %d mB) — Melt ore first!" % [
			int(head_part.get("required_mb", 288)), hmat.capitalize(), head_part_type, int(head_part.get("available_mb", 0))
		], TarosUITheme.COLOR_CRIMSON_BRIGHT)
		refresh()
		return head_part

	# Connector uses molten tank if available, otherwise non-tank binding fallback.
	var conn_cost: int = int((ModularSmelteryForgingSystem.PART_CASTS[conn_part_type] as Dictionary).get("cost_mb", 144))
	var conn_use_tank: bool = smeltery_system.get_molten_mb(hmat) >= conn_cost
	var conn_part: Dictionary = smeltery_system.cast_part(conn_part_type, hmat if conn_use_tank else gmat, conn_use_tank)

	var handle_spec: Dictionary = ModularSmelteryForgingSystem.MATERIALS.get(gmat, {}) as Dictionary
	var handle_cost: int = int((ModularSmelteryForgingSystem.PART_CASTS[handle_part_type] as Dictionary).get("cost_mb", 144))
	var handle_use_tank: bool = bool(handle_spec.get("meltable", false)) and smeltery_system.get_molten_mb(gmat) >= handle_cost
	var handle_part: Dictionary = smeltery_system.cast_part(handle_part_type, gmat, handle_use_tank)

	var weapon: Dictionary = smeltery_system.assemble_weapon(
		wtype,
		{"head": head_part, "connector": conn_part, "handle": handle_part},
		_get_active_job_id(),
		_get_active_job_level(),
		rng_seed
	)
	if bool(weapon.get("ok", false)):
		last_forged_weapon = weapon
		forged_weapons.append(weapon)
		if combat_ref != null and combat_ref.has_method("add_material"):
			combat_ref.add_material(String(weapon.get("name", "Modular Weapon")), 1)
		modular_weapon_forged.emit(weapon)
		_set_status("Forged [%s] %s · DMG %.1f · SPD %.2f · DUR %d · Slots %d" % [
			String(weapon.get("tier_name", "Common")),
			String(weapon.get("name", "")),
			float(weapon.get("damage", 0.0)),
			float(weapon.get("attack_speed", 1.0)),
			int(weapon.get("durability", 100)),
			int(weapon.get("max_modifier_slots", 3))
		], TarosUITheme.COLOR_BRASS_BRIGHT)
	else:
		_set_status("Forge failed: %s" % String(weapon.get("reason", "error")), TarosUITheme.COLOR_CRIMSON_BRIGHT)
	refresh()
	return weapon


func _ensure_kinetics_backbone() -> String:
	if kinetics_system == null:
		return ""
	if kinetics_system.get_node_count() == 0:
		kinetics_system.register_kinetic_node("workshop_wheel_0", "water_wheel", _get_player_pos(), {"water_speed_override": 2.0})
		kinetics_system.register_kinetic_node("workshop_shaft_main", "shaft", _get_player_pos() + Vector3(1, 0, 0))
		kinetics_system.connect_nodes("workshop_wheel_0", "workshop_shaft_main")
		kinetics_system.evaluate_network()
		return "workshop_shaft_main"
	if not kinetics_system.get_kinetic_node("workshop_shaft_main").is_empty():
		return "workshop_shaft_main"
	if not kinetics_system.get_kinetic_node("mill_shaft_main").is_empty():
		return "mill_shaft_main"
	kinetics_system.register_kinetic_node("workshop_shaft_main", "shaft", _get_player_pos() + Vector3(1, 0, 0))
	return "workshop_shaft_main"


func ui_add_kinetic_generator(kind: String) -> Dictionary:
	if kinetics_system == null:
		return {"ok": false, "reason": "no_kinetics_system"}
	var anchor: String = _ensure_kinetics_backbone()
	_kinetics_counter += 1
	var pos: Vector3 = _get_player_pos() + Vector3(float(_kinetics_counter), 0.0, 0.0)
	if kind == "water_wheel":
		var nid: String = "ui_water_wheel_%d" % _kinetics_counter
		kinetics_system.register_kinetic_node(nid, "water_wheel", pos, {"water_speed_override": 2.0})
		kinetics_system.connect_nodes(nid, anchor)
		var summary: Dictionary = kinetics_system.evaluate_network()
		_set_status("Added Water Wheel (%s) · Capacity %.0f SU" % [nid, float(summary.get("total_capacity_su", 0.0))], TarosUITheme.COLOR_CYAN)
		refresh()
		return {"ok": true, "node_id": nid, "summary": summary}
	elif kind == "steam_engine":
		var nid2: String = "ui_steam_engine_%d" % _kinetics_counter
		kinetics_system.register_kinetic_node(nid2, "steam_engine", pos, {"heat_tier_override": 2, "water_mb": 400.0})
		kinetics_system.connect_nodes(nid2, anchor)
		var summary2: Dictionary = kinetics_system.evaluate_network()
		_set_status("Added Steam Engine (%s) · Capacity %.0f SU" % [nid2, float(summary2.get("total_capacity_su", 0.0))], TarosUITheme.COLOR_BRASS_BRIGHT)
		refresh()
		return {"ok": true, "node_id": nid2, "summary": summary2}
	elif kind == "gear_step_up":
		var lg_id: String = "ui_large_cog_%d" % _kinetics_counter
		var sm_id: String = "ui_small_cog_%d" % _kinetics_counter
		kinetics_system.register_kinetic_node(lg_id, "large_cogwheel", pos)
		kinetics_system.register_kinetic_node(sm_id, "cogwheel", pos + Vector3(1, 0, 0))
		kinetics_system.connect_nodes(anchor, lg_id, "shaft")
		kinetics_system.connect_nodes(lg_id, sm_id, "mesh")
		var summary3: Dictionary = kinetics_system.evaluate_network()
		var sm_node: Dictionary = kinetics_system.get_kinetic_node(sm_id)
		_set_status("Added 2:1 Gear Step-Up -> %.1f RPM" % absf(float(sm_node.get("rpm", 0.0))), TarosUITheme.COLOR_EMERALD)
		refresh()
		return {"ok": true, "node_id": sm_id, "rpm": absf(float(sm_node.get("rpm", 0.0))), "summary": summary3}
	return {"ok": false, "reason": "unknown_kind"}


func ui_stamp_sheet(ingot_id: String = "brass_ingot") -> Dictionary:
	if kinetics_system == null:
		return {"ok": false, "reason": "no_kinetics_system"}
	var anchor: String = _ensure_kinetics_backbone()
	var press_id: String = "ui_mechanical_press"
	if kinetics_system.get_kinetic_node(press_id).is_empty():
		kinetics_system.register_kinetic_node(press_id, "mechanical_press", _get_player_pos() + Vector3(2, 0, 0))
		kinetics_system.connect_nodes(anchor, press_id)
	kinetics_system.evaluate_network()
	var queued: bool = kinetics_system.queue_machine_job(press_id, ingot_id, 1)
	if not queued:
		_set_status("Mechanical Press could not queue %s." % ingot_id, TarosUITheme.COLOR_CRIMSON_BRIGHT)
		refresh()
		return {"ok": false, "reason": "queue_failed"}
	var tick_res: Dictionary = kinetics_system.tick_kinetics(4.0)
	var out_name: String = ingot_id.replace("_ingot", "_sheet")
	if combat_ref != null and combat_ref.has_method("add_material"):
		combat_ref.add_material(out_name, 1)
	_set_status("Mechanical Press stamped 1x %s!" % out_name.replace("_", " ").capitalize(), TarosUITheme.COLOR_EMERALD)
	refresh()
	return {"ok": true, "output": out_name, "tick": tick_res}


func ui_crush_ore(ore_id: String = "raw_iron_ore") -> Dictionary:
	var produced_msg: String = ""
	var ok_any: bool = false
	if kinetics_system != null:
		var anchor: String = _ensure_kinetics_backbone()
		var crush_id: String = "ui_crushing_wheels"
		if kinetics_system.get_kinetic_node(crush_id).is_empty():
			kinetics_system.register_kinetic_node(crush_id, "crushing_wheels", _get_player_pos() + Vector3(3, 0, 0), {"counter_rotating": true})
			kinetics_system.connect_nodes(anchor, crush_id)
		kinetics_system.evaluate_network()
		if kinetics_system.queue_machine_job(crush_id, ore_id, 1):
			kinetics_system.tick_kinetics(6.0)
			ok_any = true
			var out_item: String = ore_id.replace("raw_", "crushed_")
			if combat_ref != null and combat_ref.has_method("add_material"):
				combat_ref.add_material(out_item, 2)
			produced_msg = "Crushing Wheels produced 2x %s!" % out_item.replace("_", " ").capitalize()
	if thermo_system != null:
		if thermo_system.get_flux_node("ui_dynamo").is_empty():
			thermo_system.register_flux_node("ui_dynamo", "steam_dynamo", _get_player_pos() + Vector3(-2, 0, 0), {"fuel": 100.0, "water_mb": 1000.0})
		if thermo_system.get_flux_node("ui_pulverizer").is_empty():
			thermo_system.register_flux_node("ui_pulverizer", "pulverizer", _get_player_pos() + Vector3(-1, 0, 0))
			thermo_system.connect_fluxduct("ui_dynamo", "ui_pulverizer", 200.0)
		thermo_system.queue_machine_job("ui_pulverizer", ore_id, 1)
		thermo_system.tick_flux_network(4.0)
		if not ok_any:
			ok_any = true
			produced_msg = "Flux Pulverizer queued 2x %s!" % ore_id.replace("_", " ").capitalize()
	if ok_any:
		_set_status(produced_msg, TarosUITheme.COLOR_CYAN)
	else:
		_set_status("No Crushing Wheels or Flux Pulverizer system bound.", TarosUITheme.COLOR_CRIMSON_BRIGHT)
	refresh()
	return {"ok": ok_any, "message": produced_msg}


func ui_deploy_arcane_ac() -> Dictionary:
	if thermo_system == null:
		return {"ok": false, "reason": "no_thermo_system"}
	_ac_counter += 1
	var eid: String = "ui_arcane_ac_%d" % _ac_counter
	var pos: Vector3 = _get_player_pos()
	var res: Dictionary = thermo_system.register_thermal_emitter(eid, "arcane_air_conditioner", pos, 14.0, true)
	var tstat: Dictionary = thermo_system.get_player_thermal_status(pos, thermo_system.current_biome_id, thermo_system.current_time_of_day_01)
	_set_status("Deployed Arcane Air Conditioner (%s) · Felt Temp now %.1f°C (%s)" % [
		eid, float(tstat.get("felt_temp_c", 22.0)), String(tstat.get("state", "comfortable")).capitalize()
	], TarosUITheme.COLOR_CYAN)
	refresh()
	return {"ok": not res.is_empty(), "emitter_id": eid, "thermal_status": tstat}


func ui_build_water_pool_2x2() -> Dictionary:
	if water_flow_system == null:
		return {"ok": false, "reason": "no_water_flow_system"}
	_pool_counter += 1
	var p: Vector3 = _get_player_pos()
	var origin := Vector3i(int(round(p.x)) + _pool_counter * 4, int(round(p.y)), int(round(p.z)))
	var cells: Array[Vector3i] = water_flow_system.build_infinite_pool_2x2(origin, true)
	water_flow_system.step_flow()
	_set_status("Placed 2x2 Infinite Water Pool (%d sources · %d active cells)" % [
		water_flow_system.get_source_count(), water_flow_system.get_active_cell_count()
	], TarosUITheme.COLOR_CYAN)
	refresh()
	return {"ok": not cells.is_empty(), "cells": cells, "source_count": water_flow_system.get_source_count()}


func ui_eat_food(food_id: String) -> Dictionary:
	if harvest_system == null:
		return {"ok": false, "reason": "no_harvest_system"}
	var res: Dictionary = harvest_system.eat_food(food_id, progression_ref, combat_ref)
	if bool(res.get("ok", false)):
		food_eaten_ui.emit(food_id, res)
		_set_status("Ate %s · +%.0f HP, +%.0f MP · Fatigue %.0f%% · Diversity %d" % [
			String(res.get("food_name", res.get("name", food_id))),
			float(res.get("hp_restored", res.get("hp_restore", 0.0))),
			float(res.get("mp_restored", res.get("mp_restore", 0.0))),
			harvest_system.get_fatigue_pct(),
			harvest_system.well_fed_diversity_streak
		], TarosUITheme.COLOR_EMERALD)
	else:
		_set_status("Cannot eat %s: %s" % [food_id, String(res.get("reason", "unknown"))], TarosUITheme.COLOR_CRIMSON_BRIGHT)
	refresh()
	return res


func ui_apply_perfume(perfume_id: String) -> Dictionary:
	if harvest_system == null:
		return {"ok": false, "reason": "no_harvest_system"}
	var res: Dictionary = harvest_system.apply_perfume(perfume_id)
	if bool(res.get("ok", false)):
		perfume_applied_ui.emit(perfume_id, res)
		_set_status("Applied %s (+5%% Affinity & +5 Luck for %s)" % [
			String(res.get("name", perfume_id)),
			String(res.get("target_group_label", "matching NPCs"))
		], TarosUITheme.COLOR_BRASS_BRIGHT)
	else:
		_set_status("Cannot apply perfume: %s" % String(res.get("reason", "unknown")), TarosUITheme.COLOR_CRIMSON_BRIGHT)
	refresh()
	return res


# ---------------------------------------------------------------------------
# UI Layout & Rendering
# ---------------------------------------------------------------------------

func _build_ui() -> void:
	if _built:
		return
	_built = true
	name = "CraftingAndShelterPanel"
	visible = false
	custom_minimum_size = Vector2(1040, 590)
	anchor_left = 0.5
	anchor_top = 0.5
	anchor_right = 0.5
	anchor_bottom = 0.5
	offset_left = -520.0
	offset_top = -295.0
	offset_right = 520.0
	offset_bottom = 295.0

	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.07, 0.08, 0.11, 0.96)
	bg.border_color = TarosUITheme.COLOR_BRASS
	bg.set_border_width_all(2)
	bg.set_corner_radius_all(8)
	bg.set_content_margin_all(14)
	add_theme_stylebox_override("panel", bg)

	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 8)
	add_child(root)

	# --- Header ---
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 12)
	root.add_child(header)

	_title_lbl = Label.new()
	_title_lbl.text = "WORKSHOP & SHELTER"
	TarosUITheme.apply_display_font(_title_lbl, 20, TarosUITheme.COLOR_BRASS_BRIGHT)
	header.add_child(_title_lbl)

	_job_lbl = _make_pill_label("Job: Blacksmith · M.1", TarosUITheme.COLOR_EMERALD)
	header.add_child(_job_lbl)

	_rep_lbl = _make_pill_label("Rep: 0", TarosUITheme.COLOR_CYAN)
	header.add_child(_rep_lbl)

	_station_lbl = _make_pill_label("Station: Portable (Bag)", TarosUITheme.COLOR_PARCHMENT)
	_station_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(_station_lbl)

	var close_btn := Button.new()
	close_btn.text = "Close [I]"
	close_btn.custom_minimum_size = Vector2(96, 32)
	close_btn.pressed.connect(close_panel)
	header.add_child(close_btn)

	# --- Category Tabs: 2 clean zero-overflow rows (Row 1: Crafting Categories, Row 2: Specialty Stations + Infuse) ---
	var tabs_wrap := VBoxContainer.new()
	tabs_wrap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tabs_wrap.add_theme_constant_override("separation", 4)
	root.add_child(tabs_wrap)

	var primary_row := HFlowContainer.new()
	primary_row.name = "PrimaryCategoryTabs"
	primary_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	primary_row.add_theme_constant_override("h_separation", 5)
	primary_row.add_theme_constant_override("v_separation", 4)
	tabs_wrap.add_child(primary_row)

	var specialty_row := HBoxContainer.new()
	specialty_row.name = "SpecialtyStationTabs"
	specialty_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	specialty_row.add_theme_constant_override("separation", 6)
	tabs_wrap.add_child(specialty_row)

	var spec_tag := Label.new()
	spec_tag.text = "STATIONS:"
	TarosUITheme.apply_bold_font(spec_tag, 11, TarosUITheme.COLOR_BRASS_BRIGHT)
	specialty_row.add_child(spec_tag)

	var specialty_ids: PackedStringArray = PackedStringArray(["smeltery", "create_flux", "kitchen_perfumes"])
	for cat in CATEGORIES:
		var cid: String = String(cat["id"])
		var is_spec: bool = specialty_ids.has(cid)
		var btn := Button.new()
		btn.name = "TabBtn_%s" % cid
		btn.text = String(cat["label"])
		btn.toggle_mode = true
		btn.button_pressed = (cid == active_category)
		btn.add_theme_font_size_override("font_size", 12)
		btn.custom_minimum_size = Vector2(0, 26)
		if is_spec:
			btn.add_theme_color_override("font_color", TarosUITheme.COLOR_BRASS_BRIGHT)
			btn.add_theme_color_override("font_pressed_color", Color("#FFF8E0"))
		btn.pressed.connect(func():
			select_tab(cid)
		)
		if is_spec:
			specialty_row.add_child(btn)
		else:
			primary_row.add_child(btn)
		_tab_buttons[cid] = btn

	var row2_spacer := Control.new()
	row2_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	specialty_row.add_child(row2_spacer)

	_shard_check = CheckButton.new()
	_shard_check.text = "Infuse Shard (+Resonance)"
	_shard_check.add_theme_font_size_override("font_size", 12)
	_shard_check.toggled.connect(func(on: bool):
		use_infused_shard = on
		refresh()
	)
	specialty_row.add_child(_shard_check)

	# --- Live Search Bar ---
	_search_edit = LineEdit.new()
	_search_edit.name = "RecipeSearchEdit"
	_search_edit.placeholder_text = "Search recipes, gear, meals, perfumes, or materials..."
	_search_edit.clear_button_enabled = true
	_search_edit.custom_minimum_size = Vector2(0, 30)
	_search_edit.text_changed.connect(func(new_text: String):
		search_query = new_text.strip_edges().to_lower()
		_rebuild_recipes()
	)
	root.add_child(_search_edit)

	# --- Main Split: Recipes/Interactive Workbench (Left) | ARK Dual Storage (Right) ---
	var split := HBoxContainer.new()
	split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	split.add_theme_constant_override("separation", 12)
	root.add_child(split)

	var left_panel := _make_subpanel("Blueprints — ALL OPEN (Lv.1+)")
	left_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_panel.size_flags_stretch_ratio = 1.65
	_left_panel_title = left_panel.get_child(0).get_child(0) as Label
	split.add_child(left_panel)
	var left_scroll := ScrollContainer.new()
	left_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	left_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left_panel.get_child(0).add_child(left_scroll)
	var left_margin := MarginContainer.new()
	left_margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_margin.add_theme_constant_override("margin_right", 14)
	left_scroll.add_child(left_margin)
	_recipe_list = VBoxContainer.new()
	_recipe_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_recipe_list.add_theme_constant_override("separation", 6)
	left_margin.add_child(_recipe_list)

	# Right: ARK-style Dual Storage (Player Bag + Workstation Internal Inventory)
	var right_col := VBoxContainer.new()
	right_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_col.size_flags_stretch_ratio = 0.95
	right_col.add_theme_constant_override("separation", 8)
	split.add_child(right_col)

	var bag_panel := _make_subpanel("Player Inventory (Drag or →)")
	bag_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right_col.add_child(bag_panel)
	var bag_v: VBoxContainer = bag_panel.get_child(0) as VBoxContainer
	var bag_title_lbl: Label = bag_v.get_child(0) as Label
	bag_v.remove_child(bag_title_lbl)
	var bag_hdr_row := HBoxContainer.new()
	bag_hdr_row.name = "PlayerInventoryHeaderRow"
	bag_hdr_row.add_theme_constant_override("separation", 6)
	bag_title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bag_hdr_row.add_child(bag_title_lbl)
	_sort_inv_btn = Button.new()
	_sort_inv_btn.name = "PlayerInventorySortBtn"
	_sort_inv_btn.text = "Sort: A-Z"
	_sort_inv_btn.tooltip_text = "Toggle Player Inventory sort order (A-Z / Quantity)"
	_sort_inv_btn.set_meta("compact_toggle", true)
	_sort_inv_btn.add_theme_font_size_override("font_size", 11)
	_sort_inv_btn.custom_minimum_size = Vector2(78, 22)
	_sort_inv_btn.pressed.connect(func():
		toggle_inventory_sort()
	)
	bag_hdr_row.add_child(_sort_inv_btn)
	bag_v.add_child(bag_hdr_row)
	var bag_scroll := ScrollContainer.new()
	bag_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	bag_v.add_child(bag_scroll)
	_player_inv_list = InventoryDropZone.new("player", self)
	_player_inv_list.name = "PlayerInventoryList"
	_player_inv_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_player_inv_list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_player_inv_list.add_theme_constant_override("separation", 4)
	bag_scroll.add_child(_player_inv_list)

	var st_panel := _make_subpanel("Workstation Internal Storage")
	st_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_station_inv_header = st_panel.get_child(0).get_child(0) as Label
	right_col.add_child(st_panel)
	var st_scroll := ScrollContainer.new()
	st_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	st_panel.get_child(0).add_child(st_scroll)
	_station_inv_list = InventoryDropZone.new("station", self)
	_station_inv_list.name = "StationInventoryList"
	_station_inv_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_station_inv_list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_station_inv_list.add_theme_constant_override("separation", 4)
	st_scroll.add_child(_station_inv_list)

	# --- Footer Actions ---
	var footer := HBoxContainer.new()
	footer.add_theme_constant_override("separation", 10)
	root.add_child(footer)

	_status_lbl = Label.new()
	_status_lbl.text = "Ready — materials draw from Workstation first, then Player bag."
	_status_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	TarosUITheme.apply_bold_font(_status_lbl, 12, TarosUITheme.COLOR_TEXT_SECONDARY)
	footer.add_child(_status_lbl)

	_lift_btn = Button.new()
	_lift_btn.text = "Lift Station [R]"
	_lift_btn.custom_minimum_size = Vector2(140, 34)
	_lift_btn.pressed.connect(func():
		if not active_station_uid.is_empty():
			request_lift_station.emit(active_station_uid)
			active_station_uid = ""
			refresh()
	)
	footer.add_child(_lift_btn)

	_place_station_btn = Button.new()
	_place_station_btn.text = "Place Station [Y]"
	_place_station_btn.custom_minimum_size = Vector2(140, 34)
	_place_station_btn.pressed.connect(func():
		request_place_carried_station.emit(0)
	)
	footer.add_child(_place_station_btn)

	_place_shelter_btn = Button.new()
	_place_shelter_btn.text = "Place Shelter"
	_place_shelter_btn.custom_minimum_size = Vector2(126, 34)
	_place_shelter_btn.pressed.connect(func():
		if job_crafting == null:
			return
		var keys: Array = job_crafting.owned_shelter_pieces.keys()
		if not keys.is_empty():
			request_place_shelter_piece.emit(String(keys[0]))
	)
	footer.add_child(_place_shelter_btn)


func _make_subpanel(title_text: String) -> PanelContainer:
	var p := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.11, 0.12, 0.17, 0.92)
	sb.border_color = Color(0.45, 0.37, 0.20, 0.85)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(6)
	sb.set_content_margin_all(8)
	p.add_theme_stylebox_override("panel", sb)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	p.add_child(v)

	var lbl := Label.new()
	lbl.text = title_text
	TarosUITheme.apply_bold_font(lbl, 13, TarosUITheme.COLOR_BRASS_BRIGHT)
	v.add_child(lbl)
	return p


func _make_card(highlight: bool = true) -> PanelContainer:
	var card := PanelContainer.new()
	var csb := StyleBoxFlat.new()
	csb.bg_color = Color(0.15, 0.17, 0.23, 0.94) if highlight else Color(0.12, 0.12, 0.16, 0.85)
	csb.border_color = TarosUITheme.COLOR_BRASS if highlight else Color(0.32, 0.30, 0.34, 0.6)
	csb.set_border_width_all(1)
	csb.set_corner_radius_all(5)
	csb.set_content_margin_all(8)
	card.add_theme_stylebox_override("panel", csb)
	return card


func _make_pill_label(text_val: String, col: Color) -> Label:
	var lbl := Label.new()
	lbl.text = text_val
	TarosUITheme.apply_bold_font(lbl, 12, col)
	return lbl


func refresh() -> void:
	if not _built:
		return
	var active_ws: Dictionary = {}
	if job_crafting != null:
		var job_info: Dictionary = job_crafting.get_starting_job(job_crafting.selected_job_id)
		var job_name: String = String(job_info.get("name", job_crafting.selected_job_id.capitalize()))
		_job_lbl.text = "Job: %s · M.%d" % [job_name, job_crafting.get_job_mastery_level()]
		_rep_lbl.text = "Rep: %.0f" % job_crafting.local_reputation
		_rep_lbl.add_theme_color_override("font_color", TarosUITheme.COLOR_CRIMSON_BRIGHT if job_crafting.local_reputation < 0.0 else TarosUITheme.COLOR_CYAN)

		active_ws = job_crafting.get_workstation(active_station_uid) if not active_station_uid.is_empty() else {}
		if active_ws.is_empty():
			active_station_uid = ""
			_station_lbl.text = "Station: Portable (Bag Only)"
			_lift_btn.disabled = true
			_lift_btn.text = "Lift Station [R]"
			_station_inv_header.text = "Workstation Storage (Walk up & press [E])"
		else:
			var is_village: bool = String(active_ws.get("owner", "player")) == "village"
			_station_lbl.text = "Station: %s%s" % [String(active_ws.get("name", "")), " [VILLAGE]" if is_village else " [OWNED]"]
			_lift_btn.disabled = false
			_lift_btn.text = "Steal (-15 Rep)" if is_village else "Lift Station [R]"
			_station_inv_header.text = "%s Internal Storage" % String(active_ws.get("name", "Station"))

		_place_station_btn.disabled = job_crafting.get_carried_workstations().is_empty()
		_place_station_btn.text = "Place Station (%d)" % job_crafting.get_carried_workstations().size()
		var total_sh: int = 0
		for k in job_crafting.owned_shelter_pieces.keys():
			total_sh += int(job_crafting.owned_shelter_pieces[k])
		_place_shelter_btn.disabled = total_sh <= 0
		_place_shelter_btn.text = "Place Shelter (%d)" % total_sh

	_rebuild_recipes()
	if job_crafting != null:
		_rebuild_inventories(active_ws)


func _rebuild_recipes() -> void:
	for c in _recipe_list.get_children():
		c.queue_free()

	if active_category == "smeltery":
		_left_panel_title.text = "Modular Smeltery & Weapon Forging (2x Ore Yield)"
		_build_smeltery_tab()
		return
	if active_category == "create_flux":
		_left_panel_title.text = "Create Steampunk Kinetics, Arcane Flux & Water Engineering"
		_build_create_flux_tab()
		return
	if active_category == "kitchen_perfumes":
		_left_panel_title.text = "HarvestCraft Kitchen Meals & 6 NPC-Targeted Perfumes (+5%)"
		_build_kitchen_perfumes_tab()
		return

	_left_panel_title.text = "Blueprints — ALL OPEN (Lv.1+)"
	if job_crafting == null:
		return

	var list: Array[Dictionary] = job_crafting.get_recipes(active_category)
	var q: String = search_query.strip_edges().to_lower()
	for rec in list:
		var rid: String = String(rec.get("id", ""))
		if not q.is_empty():
			var hay: String = (rid + " " + String(rec.get("name", ""))).to_lower()
			var matched: bool = hay.contains(q)
			if not matched:
				var rec_cost: Dictionary = rec.get("cost", {})
				for mn_k in rec_cost.keys():
					if String(mn_k).to_lower().contains(q):
						matched = true
						break
			if not matched:
				continue
		var check: Dictionary = job_crafting.can_craft(rid, active_station_uid, true)
		var ok: bool = bool(check.get("ok", false))
		var q_prev: Dictionary = job_crafting.preview_quality_tier(rid, active_station_uid, use_infused_shard)

		var card := _make_card(ok)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		card.add_child(row)

		var info := VBoxContainer.new()
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(info)

		var title := Label.new()
		title.text = "%s  [%s · OPEN Lv.1+]" % [String(rec.get("name", rid)), String(q_prev.get("name", "Common"))]
		TarosUITheme.apply_bold_font(title, 13, Color.from_string(String(q_prev.get("color", "#EAE0CC")), TarosUITheme.COLOR_PARCHMENT))
		info.add_child(title)

		var cost_parts: PackedStringArray = PackedStringArray()
		var cost: Dictionary = rec.get("cost", {})
		for mn in cost.keys():
			var need: int = int(cost[mn])
			var have: int = job_crafting.get_combined_material_count(String(mn), active_station_uid)
			cost_parts.append("%s %d/%d" % [String(mn), have, need])
		var cost_lbl := Label.new()
		cost_lbl.text = " · ".join(cost_parts)
		TarosUITheme.apply_bold_font(cost_lbl, 11, TarosUITheme.COLOR_EMERALD if ok else TarosUITheme.COLOR_TEXT_SECONDARY)
		info.add_child(cost_lbl)

		if not active_station_uid.is_empty():
			var pull_btn := Button.new()
			pull_btn.text = "Pull"
			pull_btn.tooltip_text = "Pull missing ingredients from bag & nearby stations"
			pull_btn.custom_minimum_size = Vector2(54, 34)
			pull_btn.pressed.connect(func():
				job_crafting.pull_missing_materials_to_station(rid, active_station_uid)
				refresh()
			)
			row.add_child(pull_btn)

		var craft_btn := Button.new()
		craft_btn.text = "CRAFT"
		craft_btn.disabled = not ok
		craft_btn.custom_minimum_size = Vector2(78, 34)
		craft_btn.pressed.connect(func():
			var res: Dictionary = job_crafting.craft_recipe(rid, active_station_uid, use_infused_shard, true)
			if not bool(res.get("ok", false)) and _status_lbl != null:
				_set_status(String(res.get("reason", "Cannot craft.")), TarosUITheme.COLOR_CRIMSON_BRIGHT)
			refresh()
		)
		row.add_child(craft_btn)
		_recipe_list.add_child(card)


# ---------------------------------------------------------------------------
# Tab 1: Smeltery (ModularSmelteryForgingSystem)
# ---------------------------------------------------------------------------

func _build_smeltery_tab() -> void:
	if smeltery_system == null:
		var msg := Label.new()
		msg.text = "Smeltery system not bound."
		TarosUITheme.apply_bold_font(msg, 12, TarosUITheme.COLOR_TEXT_SECONDARY)
		_recipe_list.add_child(msg)
		return

	# Live Telemetry Card: Temp, Fuel, Molten Tanks
	var tel_card := _make_card(true)
	var tel_box := VBoxContainer.new()
	tel_box.add_theme_constant_override("separation", 4)
	tel_card.add_child(tel_box)

	var fuel_st: Dictionary = smeltery_system.get_fuel_status()
	var temp_c: float = smeltery_system.get_smeltery_temp_c()
	var temp_lbl := Label.new()
	temp_lbl.name = "SmelteryTelemetryLabel"
	temp_lbl.text = "Smeltery Temp: %.0f°C  |  Fuel: %s (%.0f / %.0f mB)" % [
		temp_c,
		String(fuel_st.get("fuel_type", "none")).capitalize(),
		float(fuel_st.get("fuel_mb", 0.0)),
		float(fuel_st.get("max_fuel_mb", ModularSmelteryForgingSystem.MAX_FUEL_MB))
	]
	TarosUITheme.apply_bold_font(temp_lbl, 13, TarosUITheme.COLOR_BRASS_BRIGHT if temp_c >= 800.0 else TarosUITheme.COLOR_PARCHMENT)
	tel_box.add_child(temp_lbl)

	var tanks: Dictionary = smeltery_system.get_all_molten_tanks()
	var tank_parts: PackedStringArray = PackedStringArray()
	for mk in tanks.keys():
		var m_spec: Dictionary = ModularSmelteryForgingSystem.MATERIALS.get(String(mk), {}) as Dictionary
		tank_parts.append("%s: %d mB" % [String(m_spec.get("name", String(mk).capitalize())), int(tanks[mk])])
	var tank_lbl := Label.new()
	tank_lbl.name = "SmelteryTanksLabel"
	tank_lbl.text = "Molten Tanks (%d / %d mB): %s" % [
		smeltery_system.get_total_molten_mb(),
		ModularSmelteryForgingSystem.MAX_TANK_CAPACITY_MB,
		" · ".join(tank_parts) if not tank_parts.is_empty() else "Empty — Add Fuel & Melt Ores below"
	]
	tank_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	TarosUITheme.apply_bold_font(tank_lbl, 11, TarosUITheme.COLOR_CYAN if not tank_parts.is_empty() else TarosUITheme.COLOR_TEXT_SECONDARY)
	tel_box.add_child(tank_lbl)
	_recipe_list.add_child(tel_card)

	# Fuel Buttons Card
	var fuel_card := _make_card(true)
	var fuel_v := VBoxContainer.new()
	fuel_v.add_theme_constant_override("separation", 6)
	fuel_card.add_child(fuel_v)
	var fh := Label.new()
	fh.text = "1. Add Fuel (Raises Smeltery Temperature)"
	TarosUITheme.apply_bold_font(fh, 12, TarosUITheme.COLOR_BRASS_BRIGHT)
	fuel_v.add_child(fh)
	var fuel_row := HFlowContainer.new()
	fuel_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	fuel_row.add_theme_constant_override("h_separation", 8)
	fuel_row.add_theme_constant_override("v_separation", 6)
	fuel_v.add_child(fuel_row)
	for fspec in [
		{"id": "coal", "label": "+ Coal Coke (1150°C)"},
		{"id": "lava", "label": "+ Molten Lava (1350°C)"},
		{"id": "taros_oil", "label": "+ Taros Oil (1450°C)"}
	]:
		var fid: String = String(fspec["id"])
		var fbtn := Button.new()
		fbtn.name = "FuelBtn_%s" % fid
		fbtn.text = String(fspec["label"])
		fbtn.custom_minimum_size = Vector2(0, 30)
		fbtn.pressed.connect(func(): ui_add_smeltery_fuel(fid, 1.0))
		fuel_row.add_child(fbtn)
	_recipe_list.add_child(fuel_card)

	# Melt Ores Card (2x yield)
	var ore_card := _make_card(true)
	var ore_v := VBoxContainer.new()
	ore_v.add_theme_constant_override("separation", 6)
	ore_card.add_child(ore_v)
	var oh := Label.new()
	oh.text = "2. Melt Ores (2x Yield = 288 mB per Ore)"
	TarosUITheme.apply_bold_font(oh, 12, TarosUITheme.COLOR_BRASS_BRIGHT)
	ore_v.add_child(oh)
	var ore_flow := HFlowContainer.new()
	ore_flow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ore_flow.add_theme_constant_override("h_separation", 6)
	ore_flow.add_theme_constant_override("v_separation", 6)
	ore_v.add_child(ore_flow)
	for oid in SMELTERY_ORES:
		var m_spec: Dictionary = ModularSmelteryForgingSystem.MATERIALS.get(oid, {}) as Dictionary
		var obtn := Button.new()
		obtn.name = "MeltOreBtn_%s" % oid
		obtn.text = "Melt %s (%.0f°C)" % [String(m_spec.get("name", oid.capitalize())), float(m_spec.get("melt_temp_c", 800.0))]
		obtn.custom_minimum_size = Vector2(0, 28)
		obtn.pressed.connect(func(): ui_melt_ore(oid, 1))
		ore_flow.add_child(obtn)
	_recipe_list.add_child(ore_card)

	# Mix Alloys Card
	var alloy_card := _make_card(true)
	var alloy_row := HBoxContainer.new()
	alloy_row.add_theme_constant_override("separation", 8)
	alloy_card.add_child(alloy_row)
	var alloy_info := VBoxContainer.new()
	alloy_info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	alloy_row.add_child(alloy_info)
	var ah := Label.new()
	ah.text = "3. Mix Live Molten Alloys"
	TarosUITheme.apply_bold_font(ah, 12, TarosUITheme.COLOR_BRASS_BRIGHT)
	alloy_info.add_child(ah)
	var adesc := Label.new()
	adesc.text = "Arcane Bronze (3 Cu + 1 Sn) · Obsidian Steel (2 Fe + 1 Obs) · Astral Electrum (Au+Ag+Astral) · Sovereign Taros Alloy (2 ObsSteel + Dragonbone + Soul Amber)"
	adesc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	TarosUITheme.apply_bold_font(adesc, 11, TarosUITheme.COLOR_TEXT_SECONDARY)
	alloy_info.add_child(adesc)
	var mix_btn := Button.new()
	mix_btn.name = "MixAlloysBtn"
	mix_btn.text = "Mix Alloys"
	mix_btn.custom_minimum_size = Vector2(108, 34)
	mix_btn.pressed.connect(func(): ui_mix_alloys())
	alloy_row.add_child(mix_btn)
	_recipe_list.add_child(alloy_card)

	# Modular Weapon Forge Card
	var forge_card := _make_card(true)
	var forge_v := VBoxContainer.new()
	forge_v.add_theme_constant_override("separation", 6)
	forge_card.add_child(forge_v)
	var fgh := Label.new()
	fgh.text = "4. Forge Modular Weapon (Cast from Molten Tanks + Job Tier-Roll)"
	TarosUITheme.apply_bold_font(fgh, 12, TarosUITheme.COLOR_BRASS_BRIGHT)
	forge_v.add_child(fgh)

	var job_bonus: Dictionary = smeltery_system.get_job_craft_bonus(_get_active_job_id(), _selected_weapon_type, _get_active_job_level())
	var bonus_lbl := Label.new()
	bonus_lbl.name = "SmelteryJobBonusLabel"
	bonus_lbl.text = "Active Job Bonus (%s Lv.%d): %s · Tier Roll +%.2f · Min Tier Floor: %s" % [
		_get_active_job_id().capitalize(),
		_get_active_job_level(),
		"SPECIALTY MATCH!" if bool(job_bonus.get("is_specialty", false)) else "General Craft",
		float(job_bonus.get("tier_roll_shift", 0.0)),
		String((ModularSmelteryForgingSystem.QUALITY_TIERS[clampi(int(job_bonus.get("min_tier_floor", 0)), 0, 5)] as Dictionary)["name"])
	]
	TarosUITheme.apply_bold_font(bonus_lbl, 11, TarosUITheme.COLOR_EMERALD if bool(job_bonus.get("is_specialty", false)) else TarosUITheme.COLOR_TEXT_SECONDARY)
	forge_v.add_child(bonus_lbl)

	var sel_row := HFlowContainer.new()
	sel_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sel_row.add_theme_constant_override("h_separation", 8)
	sel_row.add_theme_constant_override("v_separation", 6)
	forge_v.add_child(sel_row)

	var wp_opt := OptionButton.new()
	wp_opt.name = "WeaponBlueprintSelect"
	for i in range(SMELTERY_WEAPONS.size()):
		var wid: String = SMELTERY_WEAPONS[i]
		wp_opt.add_item(wid.capitalize(), i)
		if wid == _selected_weapon_type:
			wp_opt.select(i)
	wp_opt.item_selected.connect(func(idx: int):
		_selected_weapon_type = SMELTERY_WEAPONS[idx]
		refresh()
	)
	sel_row.add_child(wp_opt)

	var head_opt := OptionButton.new()
	head_opt.name = "HeadMaterialSelect"
	for i in range(SMELTERY_HEAD_MATS.size()):
		var mid: String = SMELTERY_HEAD_MATS[i]
		var mname: String = String((ModularSmelteryForgingSystem.MATERIALS.get(mid, {}) as Dictionary).get("name", mid.capitalize()))
		head_opt.add_item("Head: %s" % mname, i)
		if mid == _selected_head_mat:
			head_opt.select(i)
	head_opt.item_selected.connect(func(idx: int):
		_selected_head_mat = SMELTERY_HEAD_MATS[idx]
		refresh()
	)
	sel_row.add_child(head_opt)

	var handle_opt := OptionButton.new()
	handle_opt.name = "HandleMaterialSelect"
	for i in range(SMELTERY_HANDLE_MATS.size()):
		var hid: String = SMELTERY_HANDLE_MATS[i]
		var hname: String = String((ModularSmelteryForgingSystem.MATERIALS.get(hid, {}) as Dictionary).get("name", hid.capitalize()))
		handle_opt.add_item("Handle: %s" % hname, i)
		if hid == _selected_handle_mat:
			handle_opt.select(i)
	handle_opt.item_selected.connect(func(idx: int):
		_selected_handle_mat = SMELTERY_HANDLE_MATS[idx]
		refresh()
	)
	sel_row.add_child(handle_opt)

	var forge_btn := Button.new()
	forge_btn.name = "ForgeModularWeaponBtn"
	forge_btn.text = "FORGE WEAPON"
	forge_btn.custom_minimum_size = Vector2(130, 34)
	forge_btn.pressed.connect(func(): ui_forge_modular_weapon())
	sel_row.add_child(forge_btn)

	if not last_forged_weapon.is_empty():
		var res_lbl := Label.new()
		res_lbl.name = "LastForgedWeaponLabel"
		res_lbl.text = "Last Forged: [%s] %s · DMG %.1f · SPD %.2f · DUR %d · Traits: %s" % [
			String(last_forged_weapon.get("tier_name", "Common")),
			String(last_forged_weapon.get("name", "")),
			float(last_forged_weapon.get("damage", 0.0)),
			float(last_forged_weapon.get("attack_speed", 1.0)),
			int(last_forged_weapon.get("durability", 100)),
			", ".join(last_forged_weapon.get("traits", []) as Array)
		]
		res_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		TarosUITheme.apply_bold_font(res_lbl, 11, TarosUITheme.COLOR_BRASS_BRIGHT)
		forge_v.add_child(res_lbl)

	_recipe_list.add_child(forge_card)


# ---------------------------------------------------------------------------
# Tab 2: Create & Flux (CreateKineticsSystem + ThermodynamicsAndFluxSystem + WaterFlowSystem)
# ---------------------------------------------------------------------------

func _build_create_flux_tab() -> void:
	# Telemetry Card
	var tel_card := _make_card(true)
	var tel_v := VBoxContainer.new()
	tel_v.add_theme_constant_override("separation", 4)
	tel_card.add_child(tel_v)

	# Steampunk Kinetics Telemetry
	var kin_text: String = "Steampunk Kinetics: Not bound"
	var kin_col: Color = TarosUITheme.COLOR_TEXT_SECONDARY
	if kinetics_system != null:
		var net: Dictionary = kinetics_system.get_network_summary()
		var max_rpm: float = 0.0
		var nets: Dictionary = net.get("networks", {}) as Dictionary
		for nk in nets.keys():
			max_rpm = maxf(max_rpm, absf(float((nets[nk] as Dictionary).get("max_rpm", 0.0))))
		var over: bool = bool(net.get("is_overstressed", false))
		kin_text = "Steampunk Network: %.1f RPM  |  SU %.0f / %.0f  |  Status: %s" % [
			max_rpm,
			float(net.get("total_consumed_su", 0.0)),
			float(net.get("total_capacity_su", 0.0)),
			"OVERSTRESSED!" if over else "NOMINAL"
		]
		kin_col = TarosUITheme.COLOR_CRIMSON_BRIGHT if over else TarosUITheme.COLOR_EMERALD
	var kin_lbl := Label.new()
	kin_lbl.name = "KineticsTelemetryLabel"
	kin_lbl.text = kin_text
	TarosUITheme.apply_bold_font(kin_lbl, 13, kin_col)
	tel_v.add_child(kin_lbl)

	# Arcane Flux & Thermodynamics Telemetry
	var flux_text: String = "Arcane Flux (AF) & Thermal: Not bound"
	if thermo_system != null:
		var tstat: Dictionary = thermo_system.get_player_thermal_status(_get_player_pos(), thermo_system.current_biome_id, thermo_system.current_time_of_day_01)
		var total_stored_af: float = 0.0
		var total_gen_af: float = 0.0
		for nid in thermo_system._flux_nodes.keys():
			var fn: Dictionary = thermo_system._flux_nodes[nid] as Dictionary
			total_stored_af += float(fn.get("stored_af", 0.0))
			if String(fn.get("role", "")) == "dynamo":
				var cat: Dictionary = ThermodynamicsAndFluxSystem.FLUX_NODE_CATALOG.get(String(fn.get("type", "")), {}) as Dictionary
				total_gen_af += float(cat.get("max_gen_af_s", 0.0))
		flux_text = "Arcane Flux: %.0f AF/s Gen · %.0f AF Stored  |  Ambient %.1f°C · Felt %.1f°C (%s)" % [
			total_gen_af,
			total_stored_af,
			float(tstat.get("ambient_temp_c", 22.0)),
			float(tstat.get("felt_temp_c", 22.0)),
			String(tstat.get("state", "comfortable")).capitalize()
		]
	var flux_lbl := Label.new()
	flux_lbl.name = "FluxThermalTelemetryLabel"
	flux_lbl.text = flux_text
	flux_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	TarosUITheme.apply_bold_font(flux_lbl, 12, TarosUITheme.COLOR_CYAN)
	tel_v.add_child(flux_lbl)

	if water_flow_system != null:
		var w_lbl := Label.new()
		w_lbl.name = "WaterFlowTelemetryLabel"
		w_lbl.text = "Water Hydraulics: %d Source Blocks · %d Active Water Cells" % [
			water_flow_system.get_source_count(),
			water_flow_system.get_active_cell_count()
		]
		TarosUITheme.apply_bold_font(w_lbl, 11, TarosUITheme.COLOR_PARCHMENT)
		tel_v.add_child(w_lbl)
	_recipe_list.add_child(tel_card)

	# Engineering Power & Transmission Controls
	var gen_card := _make_card(true)
	var gen_v := VBoxContainer.new()
	gen_v.add_theme_constant_override("separation", 6)
	gen_card.add_child(gen_v)
	var gh := Label.new()
	gh.text = "Rotational Power & Gear Ratios (Create Kinetics)"
	TarosUITheme.apply_bold_font(gh, 12, TarosUITheme.COLOR_BRASS_BRIGHT)
	gen_v.add_child(gh)
	var gen_row := HFlowContainer.new()
	gen_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	gen_row.add_theme_constant_override("h_separation", 8)
	gen_row.add_theme_constant_override("v_separation", 6)
	gen_v.add_child(gen_row)

	var ww_btn := Button.new()
	ww_btn.name = "AddWaterWheelBtn"
	ww_btn.text = "+ Add Water Wheel (+256 SU)"
	ww_btn.pressed.connect(func(): ui_add_kinetic_generator("water_wheel"))
	gen_row.add_child(ww_btn)

	var se_btn := Button.new()
	se_btn.name = "AddSteamEngineBtn"
	se_btn.text = "+ Add Steam Engine (+2048 SU)"
	se_btn.pressed.connect(func(): ui_add_kinetic_generator("steam_engine"))
	gen_row.add_child(se_btn)

	var gear_btn := Button.new()
	gear_btn.name = "AddGearStepUpBtn"
	gear_btn.text = "+ 2:1 Gear Step-Up (2x RPM)"
	gear_btn.pressed.connect(func(): ui_add_kinetic_generator("gear_step_up"))
	gen_row.add_child(gear_btn)
	_recipe_list.add_child(gen_card)

	# Mechanical Processing Controls
	var proc_card := _make_card(true)
	var proc_v := VBoxContainer.new()
	proc_v.add_theme_constant_override("separation", 6)
	proc_card.add_child(proc_v)
	var ph := Label.new()
	ph.text = "Steampunk & Arcane Flux Processing"
	TarosUITheme.apply_bold_font(ph, 12, TarosUITheme.COLOR_BRASS_BRIGHT)
	proc_v.add_child(ph)
	var proc_row := HFlowContainer.new()
	proc_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	proc_row.add_theme_constant_override("h_separation", 8)
	proc_row.add_theme_constant_override("v_separation", 6)
	proc_v.add_child(proc_row)

	var press_brass := Button.new()
	press_brass.name = "StampBrassSheetBtn"
	press_brass.text = "Stamp Brass Sheet (Press)"
	press_brass.pressed.connect(func(): ui_stamp_sheet("brass_ingot"))
	proc_row.add_child(press_brass)

	var press_iron := Button.new()
	press_iron.name = "StampIronSheetBtn"
	press_iron.text = "Stamp Iron Sheet (Press)"
	press_iron.pressed.connect(func(): ui_stamp_sheet("iron_ingot"))
	proc_row.add_child(press_iron)

	var crush_btn := Button.new()
	crush_btn.name = "CrushOreBtn"
	crush_btn.text = "Crush Ore 2x (Crushing Wheels / Pulverizer)"
	crush_btn.pressed.connect(func(): ui_crush_ore("raw_iron_ore"))
	proc_row.add_child(crush_btn)
	_recipe_list.add_child(proc_card)

	# Thermal & Hydraulics Controls
	var env_card := _make_card(true)
	var env_v := VBoxContainer.new()
	env_v.add_theme_constant_override("separation", 6)
	env_card.add_child(env_v)
	var eh := Label.new()
	eh.text = "Thermal Regulation & Water Hydraulics"
	TarosUITheme.apply_bold_font(eh, 12, TarosUITheme.COLOR_BRASS_BRIGHT)
	env_v.add_child(eh)
	var env_row := HFlowContainer.new()
	env_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	env_row.add_theme_constant_override("h_separation", 8)
	env_row.add_theme_constant_override("v_separation", 6)
	env_v.add_child(env_row)

	var ac_btn := Button.new()
	ac_btn.name = "DeployArcaneACBtn"
	ac_btn.text = "Deploy Arcane Air Conditioner (ARK Regulator)"
	ac_btn.pressed.connect(func(): ui_deploy_arcane_ac())
	env_row.add_child(ac_btn)

	var pool_btn := Button.new()
	pool_btn.name = "PlaceWaterPoolBtn"
	pool_btn.text = "Scoop / Place Water Source (2x2 Infinite Pool)"
	pool_btn.pressed.connect(func(): ui_build_water_pool_2x2())
	env_row.add_child(pool_btn)
	_recipe_list.add_child(env_card)


# ---------------------------------------------------------------------------
# Tab 3: Kitchen & Perfumes (HarvestFoodAndPerfumeSystem)
# ---------------------------------------------------------------------------

func _build_kitchen_perfumes_tab() -> void:
	if harvest_system == null:
		var msg := Label.new()
		msg.text = "HarvestCraft Kitchen & Perfume system not bound."
		TarosUITheme.apply_bold_font(msg, 12, TarosUITheme.COLOR_TEXT_SECONDARY)
		_recipe_list.add_child(msg)
		return

	# Status Card
	var st_card := _make_card(true)
	var st_v := VBoxContainer.new()
	st_v.add_theme_constant_override("separation", 4)
	st_card.add_child(st_v)

	var active_perf: Dictionary = harvest_system.get_active_perfume()
	var perf_str: String = "None"
	if not active_perf.is_empty():
		perf_str = "%s (+5%% Affinity & +5 Luck · %ds)" % [
			String(active_perf.get("name", "")),
			int(round(float(active_perf.get("remaining_sec", 0.0))))
		]
	var status_line := Label.new()
	status_line.name = "KitchenStatusLabel"
	status_line.text = "Well-Fed Diversity Streak: %d / %d  |  Fatigue: %.0f%% (%s)  |  Active Perfume: %s" % [
		harvest_system.well_fed_diversity_streak,
		HarvestFoodAndPerfumeSystem.MAX_DIVERSITY_WINDOW,
		harvest_system.get_fatigue_pct(),
		harvest_system.get_vital_state_label(),
		perf_str
	]
	status_line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	TarosUITheme.apply_bold_font(status_line, 12, TarosUITheme.COLOR_BRASS_BRIGHT)
	st_v.add_child(status_line)
	_recipe_list.add_child(st_card)

	var q: String = search_query.strip_edges().to_lower()

	# 6 NPC-Targeted Perfumes (+5%)
	var perf_hdr := Label.new()
	perf_hdr.text = "6 NPC-Targeted Perfumes (+5% Affinity / Trade Yield & +5 Luck)"
	TarosUITheme.apply_bold_font(perf_hdr, 13, TarosUITheme.COLOR_CYAN)
	_recipe_list.add_child(perf_hdr)

	for pid in harvest_system.get_perfume_ids():
		var pspec: Dictionary = harvest_system.get_perfume_spec(pid)
		var pname: String = String(pspec.get("name", pid))
		var ptarget: String = String(pspec.get("target_group_label", ""))
		if not q.is_empty() and not (pid + " " + pname + " " + ptarget).to_lower().contains(q):
			continue
		var is_active: bool = harvest_system.active_perfume_id == pid
		var pcard := _make_card(is_active)
		var prow := HBoxContainer.new()
		prow.add_theme_constant_override("separation", 8)
		pcard.add_child(prow)

		var pinfo := VBoxContainer.new()
		pinfo.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		prow.add_child(pinfo)

		var pt := Label.new()
		pt.text = "%s%s" % [pname, " [ACTIVE]" if is_active else ""]
		TarosUITheme.apply_bold_font(pt, 12, TarosUITheme.COLOR_BRASS_BRIGHT if is_active else TarosUITheme.COLOR_PARCHMENT)
		pinfo.add_child(pt)

		var pd := Label.new()
		pd.text = "Charms: %s (+5%% Trade Yield & +5 Luck)" % ptarget
		pd.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		TarosUITheme.apply_bold_font(pd, 11, TarosUITheme.COLOR_EMERALD)
		pinfo.add_child(pd)

		var pbtn := Button.new()
		pbtn.name = "ApplyPerfumeBtn_%s" % pid
		pbtn.text = "Apply +5%"
		pbtn.custom_minimum_size = Vector2(96, 32)
		pbtn.pressed.connect(func(): ui_apply_perfume(pid))
		prow.add_child(pbtn)
		_recipe_list.add_child(pcard)

	# HarvestCraft Meals
	var food_hdr := Label.new()
	food_hdr.text = "HarvestCraft Meals (Restore HP/MP/Stamina, Cut Fatigue, Boost Regen)"
	TarosUITheme.apply_bold_font(food_hdr, 13, TarosUITheme.COLOR_EMERALD)
	_recipe_list.add_child(food_hdr)

	for fid in harvest_system.get_food_ids():
		var fspec: Dictionary = harvest_system.get_food_spec(fid)
		var fname: String = String(fspec.get("name", fid))
		if not q.is_empty() and not (fid + " " + fname).to_lower().contains(q):
			continue
		var fcard := _make_card(true)
		var frow := HBoxContainer.new()
		frow.add_theme_constant_override("separation", 8)
		fcard.add_child(frow)

		var finfo := VBoxContainer.new()
		finfo.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		frow.add_child(finfo)

		var ft := Label.new()
		ft.text = "%s [%s]" % [fname, String(fspec.get("tier", "hearty")).capitalize()]
		TarosUITheme.apply_bold_font(ft, 12, TarosUITheme.COLOR_PARCHMENT)
		finfo.add_child(ft)

		var fd := Label.new()
		fd.text = "+%.0f HP · +%.0f MP · -%.0f%% Fatigue · Regen +%.1f HP/s" % [
			float(fspec.get("hp_restore", 0.0)),
			float(fspec.get("mp_restore", 0.0)),
			float(fspec.get("fatigue_reduction", 0.0)),
			float(fspec.get("hp_regen_per_sec", 0.0))
		]
		TarosUITheme.apply_bold_font(fd, 11, TarosUITheme.COLOR_TEXT_SECONDARY)
		finfo.add_child(fd)

		var ebtn := Button.new()
		ebtn.name = "EatFoodBtn_%s" % fid
		ebtn.text = "Eat"
		ebtn.custom_minimum_size = Vector2(74, 32)
		ebtn.pressed.connect(func(): ui_eat_food(fid))
		frow.add_child(ebtn)
		_recipe_list.add_child(fcard)


func _rebuild_inventories(active_ws: Dictionary) -> void:
	for c in _player_inv_list.get_children():
		_player_inv_list.remove_child(c)
		c.queue_free()
	for c in _station_inv_list.get_children():
		_station_inv_list.remove_child(c)
		c.queue_free()

	var bag: Dictionary = job_crafting.get_player_materials_snapshot()
	var can_transfer: bool = not active_ws.is_empty()
	var sorted_keys: Array[String] = get_sorted_player_material_keys()
	for mat_name: String in sorted_keys:
		var qty: int = int(bag.get(mat_name, 0))
		if qty <= 0:
			continue
		var r := InventoryItemRow.new(mat_name, qty, "player", self)
		r.name = "PlayerInvRow_%s" % mat_name.replace(" ", "_")
		var lbl := Label.new()
		lbl.text = "%s: %d" % [mat_name, qty]
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		TarosUITheme.apply_bold_font(lbl, 12, TarosUITheme.COLOR_PARCHMENT)
		r.add_child(lbl)
		if can_transfer:
			var dep_btn := Button.new()
			dep_btn.text = "→ Deposit"
			dep_btn.custom_minimum_size = Vector2(78, 24)
			var m_key: String = mat_name
			dep_btn.pressed.connect(func():
				job_crafting.deposit_to_station(active_station_uid, m_key, 1)
			)
			r.add_child(dep_btn)
		_player_inv_list.add_child(r)

	if can_transfer:
		var st_inv: Dictionary = active_ws.get("station_inventory", {})
		var st_keys: Array[String] = []
		for sk in st_inv.keys():
			if int(st_inv[sk]) > 0:
				st_keys.append(String(sk))
		if inventory_sort_mode == "qty":
			st_keys.sort_custom(func(a: String, b: String) -> bool:
				var qa: int = int(st_inv.get(a, 0))
				var qb: int = int(st_inv.get(b, 0))
				if qa != qb:
					return qa > qb
				return a.nocasecmp_to(b) < 0
			)
		else:
			st_keys.sort_custom(func(a: String, b: String) -> bool:
				return a.nocasecmp_to(b) < 0
			)
		for mat_name: String in st_keys:
			var qty: int = int(st_inv[mat_name])
			var r2 := InventoryItemRow.new(mat_name, qty, "station", self)
			r2.name = "StationInvRow_%s" % mat_name.replace(" ", "_")
			var lbl2 := Label.new()
			lbl2.text = "%s: %d" % [mat_name, qty]
			lbl2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			lbl2.mouse_filter = Control.MOUSE_FILTER_IGNORE
			TarosUITheme.apply_bold_font(lbl2, 12, TarosUITheme.COLOR_CYAN)
			r2.add_child(lbl2)
			var w_btn := Button.new()
			w_btn.text = "← Take"
			w_btn.custom_minimum_size = Vector2(68, 24)
			var m_key2: String = mat_name
			w_btn.pressed.connect(func():
				job_crafting.withdraw_from_station(active_station_uid, m_key2, 1)
			)
			r2.add_child(w_btn)
			_station_inv_list.add_child(r2)
	else:
		var hint := Label.new()
		hint.text = "Approach any village or placed workstation\nand press [E] to access its internal storage."
		hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		TarosUITheme.apply_bold_font(hint, 11, TarosUITheme.COLOR_TEXT_SECONDARY)
		_station_inv_list.add_child(hint)
