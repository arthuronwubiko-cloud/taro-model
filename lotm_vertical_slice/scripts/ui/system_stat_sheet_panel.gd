class_name SystemStatSheetPanel
extends PanelContainer

## Refined "SYSTEM // INTERFACE v4.2" Character Stat Sheet UI.
## High-contrast Manhwa System Interface panel featuring:
## - Header Bar: SYSTEM // INTERFACE v4.2 + [ ONLINE ] pill + Close [C / Esc]
## - Identity Block (2-column): USER/ROLE/TITLE | RANK/LV/GUILD
## - VITAL TELEMETRY: Segmented HP & MP bars with REGEN, STAMINA, FATIGUE, STATE
## - CORE ATTRIBUTES (UNSPENT POINTS): All 8 stats showing base (+dynamic_bonus) + [+] buttons
## - COMBAT & AFFINITY METRICS: ATK POWER, DEFENSE, MAGIC ATK, CRIT RATE/DMG, EVASION,
##   ELEMENTAL RES (Dark/Fire/Ice/Light), EQUIPPED GEAR summary & Active Perfume
## - EQUIPPED SKILLS & TRAITS: [ACTIVE] & [PASSIVE] lists
## - format_system_telemetry_text() matching the exact box-drawing layout.

signal close_requested()
signal attribute_allocated(attr_key: String, new_base: int)

const COL_BG := Color(0.055, 0.075, 0.125, 0.96)
const COL_CARD := Color(0.082, 0.112, 0.180, 0.92)
const COL_BORDER := Color(0.24, 0.72, 0.96, 0.88)
const COL_CYAN := Color(0.36, 0.88, 1.00)
const COL_ONLINE := Color(0.28, 0.95, 0.62)
const COL_GOLD := Color(0.98, 0.82, 0.34)
const COL_MUTED := Color(0.66, 0.75, 0.86)
const COL_TEXT := Color(0.93, 0.96, 1.00)
const COL_HP := Color(0.92, 0.26, 0.34)
const COL_MP := Color(0.26, 0.66, 0.98)

const LEFT_ATTRS: Array[Array] = [
	["strength", "STRENGTH"],
	["agility", "AGILITY"],
	["vitality", "VITALITY"],
	["endurance", "ENDURANCE"],
]

const RIGHT_ATTRS: Array[Array] = [
	["intelligence", "INTELLIGENCE"],
	["wisdom", "WISDOM"],
	["perception", "PERCEPTION"],
	["luck", "LUCK"],
]

var player: PlayerController = null
var progression: ProgressionSystem = null
var combat: CombatAndCraftingSystem = null
var harvest_food_system: HarvestFoodAndPerfumeSystem = null
var guild_system: GuildSystem = null
var fruit_system: Node = null
var skill_tree: SkillTreeSystem = null
var meditation_system: Node = null

# UI references
var _header_title_lbl: Label
var _online_pill_lbl: Label
var _close_btn: Button

var _user_lbl: Label
var _role_lbl: Label
var _title_lbl: Label
var _rank_lbl: Label
var _level_lbl: Label
var _guild_lbl: Label

var _hp_bar_lbl: Label
var _hp_val_lbl: Label
var _mp_bar_lbl: Label
var _mp_val_lbl: Label
var _stamina_fatigue_lbl: Label

var _unspent_lbl: Label
var _attr_value_labels: Dictionary = {} # attr_key -> Label
var _attr_plus_buttons: Dictionary = {} # attr_key -> Button

var _atk_lbl: Label
var _def_lbl: Label
var _matk_lbl: Label
var _crit_rate_lbl: Label
var _crit_dmg_lbl: Label
var _evasion_lbl: Label
var _elem_res_lbl: Label
var _gear_summary_lbl: Label
var _perfume_lbl: Label
var _cultivation_lbl: Label

var _active_skills_lbl: Label
var _passive_traits_lbl: Label

var _built: bool = false
var _animating_open: bool = false


func _ready() -> void:
	_ensure_built()


func _is_reduced_motion() -> bool:
	var p: Node = get_parent()
	if p != null and "settings_system" in p:
		var ss: Variant = p.get("settings_system")
		if ss != null and "reduced_motion" in ss:
			return bool(ss.get("reduced_motion"))
	return false


func _notification(what: int) -> void:
	if what == NOTIFICATION_VISIBILITY_CHANGED and visible and not _animating_open:
		_ensure_built()
		_animating_open = true
		TarosUITheme.animate_modal_open(self, _is_reduced_motion())
		TarosUITheme.focus_first_interactive(self)
		_animating_open = false


func open_panel() -> void:
	_ensure_built()
	refresh()
	_animating_open = true
	TarosUITheme.animate_modal_open(self, _is_reduced_motion())
	TarosUITheme.focus_first_interactive(self)
	_animating_open = false


func close_panel() -> void:
	TarosUITheme.animate_modal_close(self, _is_reduced_motion())
	close_requested.emit()



func _ensure_built() -> void:
	if _built:
		return
	_built = true
	name = "SystemStatSheetPanel"
	set_anchors_preset(Control.PRESET_CENTER)
	grow_horizontal = Control.GROW_DIRECTION_BOTH
	grow_vertical = Control.GROW_DIRECTION_BOTH
	custom_minimum_size = Vector2(780.0, 615.0)
	offset_left = -390.0
	offset_right = 390.0
	offset_top = -300.0
	offset_bottom = 315.0

	var root_sb := StyleBoxFlat.new()
	root_sb.bg_color = COL_BG
	root_sb.border_color = COL_BORDER
	root_sb.set_border_width_all(2)
	root_sb.set_corner_radius_all(8)
	root_sb.content_margin_left = 12
	root_sb.content_margin_right = 12
	root_sb.content_margin_top = 8
	root_sb.content_margin_bottom = 8
	add_theme_stylebox_override("panel", root_sb)

	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(scroll)

	var content_margin := MarginContainer.new()
	content_margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content_margin.add_theme_constant_override("margin_right", 6)
	content_margin.add_theme_constant_override("margin_bottom", 2)
	scroll.add_child(content_margin)

	var vbox := VBoxContainer.new()
	vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vbox.add_theme_constant_override("separation", 5)
	content_margin.add_child(vbox)

	# --- 1. Header Bar ---
	var header_row := HBoxContainer.new()
	header_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header_row.add_theme_constant_override("separation", 8)
	vbox.add_child(header_row)

	_header_title_lbl = _make_label("SYSTEM // INTERFACE v4.2", 15, COL_CYAN)
	_header_title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header_row.add_child(_header_title_lbl)

	var pill_box := PanelContainer.new()
	var pill_sb := StyleBoxFlat.new()
	pill_sb.bg_color = Color(0.06, 0.22, 0.16, 0.92)
	pill_sb.border_color = COL_ONLINE
	pill_sb.set_border_width_all(1)
	pill_sb.set_corner_radius_all(4)
	pill_sb.content_margin_left = 8
	pill_sb.content_margin_right = 8
	pill_sb.content_margin_top = 2
	pill_sb.content_margin_bottom = 2
	pill_box.add_theme_stylebox_override("panel", pill_sb)
	_online_pill_lbl = _make_label("[ ONLINE ]", 11, COL_ONLINE)
	pill_box.add_child(_online_pill_lbl)
	header_row.add_child(pill_box)

	_close_btn = Button.new()
	_close_btn.text = "Close [C / Esc]"
	_close_btn.add_theme_font_size_override("font_size", 12)
	_close_btn.custom_minimum_size = Vector2(114.0, 24.0)
	_close_btn.pressed.connect(func() -> void:
		close_requested.emit()
	)
	header_row.add_child(_close_btn)

	# --- 2. Identity Block (2-Column) ---
	var id_card := _make_section_card(vbox, "")
	var id_grid := GridContainer.new()
	id_grid.columns = 2
	id_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	id_grid.add_theme_constant_override("h_separation", 18)
	id_grid.add_theme_constant_override("v_separation", 2)
	id_card.add_child(id_grid)

	_user_lbl = _make_label("USER  : Adventurer", 12, COL_TEXT)
	_rank_lbl = _make_label("RANK  : [ F-CLASS ]", 12, COL_GOLD)
	_role_lbl = _make_label("ROLE  : Unawakened Mortal", 12, COL_TEXT)
	_level_lbl = _make_label("LV.   : 1 (0%)", 12, COL_CYAN)
	_title_lbl = _make_label("TITLE : F-Rank Initiate", 12, COL_MUTED)
	_guild_lbl = _make_label("GUILD : Solo", 12, COL_MUTED)
	for lbl in [_user_lbl, _rank_lbl, _role_lbl, _level_lbl, _title_lbl, _guild_lbl]:
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		id_grid.add_child(lbl)

	# --- 3. VITAL TELEMETRY ---
	var vital_card := _make_section_card(vbox, "VITAL TELEMETRY")
	var hp_row := HBoxContainer.new()
	hp_row.add_theme_constant_override("separation", 10)
	_hp_bar_lbl = _make_label("HP [██████████]", 12, COL_HP)
	_hp_val_lbl = _make_label("100 / 100   REGEN: +0.5/s", 12, COL_TEXT)
	_hp_val_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hp_row.add_child(_hp_bar_lbl)
	hp_row.add_child(_hp_val_lbl)
	vital_card.add_child(hp_row)

	var mp_row := HBoxContainer.new()
	mp_row.add_theme_constant_override("separation", 10)
	_mp_bar_lbl = _make_label("MP [██████████]", 12, COL_MP)
	_mp_val_lbl = _make_label("80 / 80     REGEN: +0.8/s", 12, COL_TEXT)
	_mp_val_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mp_row.add_child(_mp_bar_lbl)
	mp_row.add_child(_mp_val_lbl)
	vital_card.add_child(mp_row)

	_stamina_fatigue_lbl = _make_label("STAMINA: 100%   |   FATIGUE: 0%   |   STATE: Normal", 11, COL_MUTED)
	vital_card.add_child(_stamina_fatigue_lbl)

	# --- 4. CORE ATTRIBUTES ---
	var attr_card := _make_section_card(vbox, "CORE ATTRIBUTES")
	_unspent_lbl = _make_label("UNSPENT POINTS: [10]", 12, COL_GOLD)
	attr_card.add_child(_unspent_lbl)

	var attr_cols := HBoxContainer.new()
	attr_cols.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	attr_cols.add_theme_constant_override("separation", 16)
	attr_card.add_child(attr_cols)

	var left_col := VBoxContainer.new()
	left_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_col.add_theme_constant_override("separation", 2)
	attr_cols.add_child(left_col)

	var right_col := VBoxContainer.new()
	right_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_col.add_theme_constant_override("separation", 2)
	attr_cols.add_child(right_col)

	for pair in LEFT_ATTRS:
		_add_attribute_row(left_col, String(pair[0]), String(pair[1]))
	for pair in RIGHT_ATTRS:
		_add_attribute_row(right_col, String(pair[0]), String(pair[1]))

	# --- 5. COMBAT & AFFINITY METRICS ---
	var combat_card := _make_section_card(vbox, "COMBAT & AFFINITY METRICS")
	var c_grid := GridContainer.new()
	c_grid.columns = 2
	c_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	c_grid.add_theme_constant_override("h_separation", 18)
	c_grid.add_theme_constant_override("v_separation", 2)
	combat_card.add_child(c_grid)

	_atk_lbl = _make_label("ATK POWER  : 0", 12, COL_TEXT)
	_crit_rate_lbl = _make_label("CRIT RATE  : 5.0%", 12, COL_TEXT)
	_def_lbl = _make_label("DEFENSE    : 0", 12, COL_TEXT)
	_crit_dmg_lbl = _make_label("CRIT DAMAGE: 150.0%", 12, COL_TEXT)
	_matk_lbl = _make_label("MAGIC ATK  : 0", 12, COL_TEXT)
	_evasion_lbl = _make_label("EVASION    : 2.0%", 12, COL_TEXT)
	for cl in [_atk_lbl, _crit_rate_lbl, _def_lbl, _crit_dmg_lbl, _matk_lbl, _evasion_lbl]:
		cl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		c_grid.add_child(cl)

	_elem_res_lbl = _make_label("ELEMENTAL RES : Dark [0%]  Fire [0%]  Ice [0%]  Light [0%]", 11, COL_CYAN)
	combat_card.add_child(_elem_res_lbl)

	_gear_summary_lbl = _make_label("EQUIPPED GEAR : Weapon: Bare Fists | Armor: None | Ammo: None", 11, COL_MUTED)
	_gear_summary_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	combat_card.add_child(_gear_summary_lbl)

	_perfume_lbl = _make_label("ACTIVE PERFUME: None", 11, COL_GOLD)
	combat_card.add_child(_perfume_lbl)

	_cultivation_lbl = _make_label("CULTIVATION   : Idle", 11, COL_ONLINE)
	_cultivation_lbl.visible = false
	combat_card.add_child(_cultivation_lbl)

	# --- 6. EQUIPPED SKILLS & TRAITS ---
	var skills_card := _make_section_card(vbox, "EQUIPPED SKILLS & TRAITS")
	_active_skills_lbl = _make_label("[ACTIVE]  Basic Strike, Quick Dash", 11, COL_TEXT)
	_active_skills_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	skills_card.add_child(_active_skills_lbl)

	_passive_traits_lbl = _make_label("[PASSIVE] Mortal Resilience", 11, COL_MUTED)
	_passive_traits_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	skills_card.add_child(_passive_traits_lbl)


func _make_section_card(parent: Control, title: String) -> VBoxContainer:
	var card := PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var sb := StyleBoxFlat.new()
	sb.bg_color = COL_CARD
	sb.border_color = Color(0.24, 0.72, 0.96, 0.35)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(6)
	sb.content_margin_left = 10
	sb.content_margin_right = 10
	sb.content_margin_top = 5
	sb.content_margin_bottom = 5
	card.add_theme_stylebox_override("panel", sb)
	parent.add_child(card)

	var inner := VBoxContainer.new()
	inner.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	inner.add_theme_constant_override("separation", 2)
	card.add_child(inner)

	if not title.is_empty():
		var header := _make_label("── %s ──" % title, 11, COL_CYAN)
		inner.add_child(header)
	return inner


func _make_label(txt: String, font_size: int, color: Color) -> Label:
	var l := Label.new()
	l.text = txt
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", color)
	return l


func _add_attribute_row(parent: Control, attr_key: String, display_name: String) -> void:
	var row := HBoxContainer.new()
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_theme_constant_override("separation", 6)
	parent.add_child(row)

	var name_lbl := _make_label("%-12s :" % display_name, 12, COL_MUTED)
	name_lbl.custom_minimum_size = Vector2(102.0, 0.0)
	row.add_child(name_lbl)

	var val_lbl := _make_label("10 (+0)", 12, COL_TEXT)
	val_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	val_lbl.clip_text = true
	row.add_child(val_lbl)
	_attr_value_labels[attr_key] = val_lbl

	var tip_map: Dictionary = {
		"strength": "+3 Melee ATK, +2% Heavy Stagger",
		"agility": "+1.5% Move Speed, +1.0% Evasion & Crit",
		"vitality": "+10 Max HP, +2% Stagger Resist",
		"endurance": "+8 Max Stamina, +4% Stamina Regen",
		"intelligence": "+3 Arcane/Pathway Power, +8 Max Spirit",
		"wisdom": "+4% Spirit Regen, +2% Status Resist",
		"perception": "+1.2% Crit Rate, +5% Crit Damage",
		"luck": "+2% Loot Quality, +1% Rare Drop Chance",
	}
	var tip_txt: String = String(tip_map.get(attr_key, "+1 %s" % display_name))
	row.tooltip_text = "%s: %s" % [display_name, tip_txt]
	name_lbl.tooltip_text = row.tooltip_text
	val_lbl.tooltip_text = row.tooltip_text
	var plus_btn := Button.new()
	plus_btn.text = "[+]"
	plus_btn.tooltip_text = "Allocate +1 %s (%s)" % [display_name, tip_txt]
	plus_btn.add_theme_font_size_override("font_size", 11)
	plus_btn.custom_minimum_size = Vector2(34.0, 22.0)
	plus_btn.pressed.connect(func() -> void:
		allocate_attribute(attr_key, 1)
	)
	row.add_child(plus_btn)
	_attr_plus_buttons[attr_key] = plus_btn


func bind_systems(
	p_player: PlayerController,
	p_progression: ProgressionSystem = null,
	p_combat: CombatAndCraftingSystem = null,
	p_harvest_food: HarvestFoodAndPerfumeSystem = null,
	p_guild: GuildSystem = null,
	p_fruit: Node = null,
	p_skill_tree: SkillTreeSystem = null,
	p_meditation: Node = null
) -> void:
	_ensure_built()
	player = p_player
	progression = p_progression if p_progression != null else (p_player.progression if p_player != null else null)
	combat = p_combat if p_combat != null else (p_player.combat if p_player != null else null)
	harvest_food_system = p_harvest_food if p_harvest_food != null else (p_player.harvest_food_system if p_player != null else null)
	guild_system = p_guild
	fruit_system = p_fruit
	skill_tree = p_skill_tree if p_skill_tree != null else (p_player.skill_tree if p_player != null else null)
	meditation_system = p_meditation if p_meditation != null else (p_player.meditation_system if p_player != null else null)
	refresh()


func allocate_attribute(attr_key: String, amount: int = 1) -> bool:
	var ok: bool = false
	var new_base: int = 10
	if player != null and player.has_method("allocate_core_attribute"):
		ok = bool(player.allocate_core_attribute(attr_key, amount))
		if ok:
			new_base = int(player.core_attribute_points.get(attr_key.to_lower(), 10))
	elif progression != null and progression.unspent_stat_points >= amount:
		var mapped: String = "Strength"
		match attr_key.to_lower():
			"strength": mapped = "Strength"
			"endurance": mapped = "Stamina"
			"intelligence": mapped = "Codesses"
			"luck": mapped = "Luck"
			_: mapped = "Strength"
		ok = progression.allocate_stat(mapped, amount)
		new_base = int(progression.stats.get(mapped, 10))
	if ok:
		attribute_allocated.emit(attr_key.to_lower(), new_base)
		refresh()
	return ok


func get_attribute_button(attr_key: String) -> Button:
	return _attr_plus_buttons.get(attr_key.to_lower(), null) as Button


func _build_segmented_bar(ratio: float, segments: int = 10) -> String:
	var filled: int = clampi(int(round(clampf(ratio, 0.0, 1.0) * float(segments))), 0, segments)
	return "█".repeat(filled) + "░".repeat(segments - filled)


func _collect_telemetry_snapshot() -> Dictionary:
	var user_name: String = progression.character_name if progression != null else "Adventurer"
	var pathway_name: String = progression.pathway if progression != null else "Unawakened Mortal"
	var work_name: String = progression.line_of_work if progression != null else "Wayfarer"
	var role_text: String = "%s / %s" % [work_name, pathway_name]

	var guild_rank: String = guild_system.current_rank if guild_system != null else "F"
	var guild_title: String = "F-Rank Initiate"
	if guild_system != null and GuildSystem.RANK_TABLE.has(guild_rank):
		guild_title = String((GuildSystem.RANK_TABLE[guild_rank] as Dictionary).get("crest_title", "%s-Rank Adventurer" % guild_rank))
	var guild_name: String = "Taros Adventurers' Guild" if (guild_system != null and guild_system.registered) else "Solo"

	var lvl: int = progression.level if progression != null else 1
	var xp_cur: int = progression.xp if progression != null else 0
	var xp_next: int = progression.get_xp_for_next_level() if progression != null else 145
	var xp_pct: int = clampi(int(round(100.0 * float(xp_cur) / maxf(1.0, float(xp_next)))), 0, 100)

	var hp_cur: float = progression.hp if progression != null else 100.0
	var hp_max: float = progression.max_hp if progression != null else 100.0
	var mp_cur: float = progression.spirituality if progression != null else 80.0
	var mp_max: float = progression.max_spirituality if progression != null else 80.0
	var stam_cur: float = progression.stamina if progression != null else 100.0
	var stam_max: float = progression.max_stamina if progression != null else 100.0
	var stam_pct: int = clampi(int(round(100.0 * stam_cur / maxf(1.0, stam_max))), 0, 100)

	var hfs: HarvestFoodAndPerfumeSystem = harvest_food_system
	if hfs == null and player != null:
		hfs = player.harvest_food_system
	var hp_regen: float = hfs.get_active_hp_regen() if hfs != null else 0.5
	var mp_regen: float = hfs.get_active_mp_regen() if hfs != null else 0.8
	var fatigue_pct: int = int(round(hfs.get_fatigue_pct())) if hfs != null else 0
	var state_label: String = hfs.get_vital_state_label() if hfs != null else "Normal"
	if state_label == "Normal" and progression != null and progression.pathway != "Unawakened Mortal":
		state_label = "Awakened"

	var unspent: int = progression.unspent_stat_points if progression != null else 0
	var eff_attrs: Dictionary = {}
	var metrics: Dictionary = {}
	var w_name: String = "Bare Fists"
	var a_name: String = "None"
	var ammo_name: String = "None"

	if player != null:
		eff_attrs = player.get_effective_core_attributes()
		metrics = player.get_combat_metrics()
		var wi: Dictionary = player.get_equipped_weapon_info()
		w_name = String(wi.get("name", "Bare Fists"))
		var an: String = player.get_equipped_armor_name()
		a_name = an if not an.is_empty() else "None"
		if not player.equipped_ammo_id.is_empty() and GameCatalog.AMMO_CATALOG.has(player.equipped_ammo_id):
			ammo_name = String((GameCatalog.AMMO_CATALOG[player.equipped_ammo_id] as Dictionary).get("name", player.equipped_ammo_id))
	else:
		for k in GameCatalog.CORE_STAT_KEYS:
			eff_attrs[k] = {"base": 10, "bonus": 0, "total": 10}
		metrics = {
			"atk_power": 28, "defense": 30, "magic_atk": 35,
			"crit_rate": 13.0, "crit_damage": 161.0, "evasion": 8.0,
			"luck": 10, "elemental_res": {"dark": 0, "fire": 0, "ice": 0, "light": 0}
		}

	var active_perfume: Dictionary = hfs.get_active_perfume() if hfs != null else {}
	var perfume_text: String = "None"
	if not active_perfume.is_empty():
		perfume_text = "%s (+5%% Affinity & +5 Luck · %s)" % [
			String(active_perfume.get("name", "")),
			String(active_perfume.get("target_group_label", "Matched NPCs"))
		]

	var active_skills: Array[String] = ["Combo Strike", "Evade Dash"]
	if progression != null and progression.pathway != "Unawakened Mortal":
		active_skills.append("%s Arts [Z/X/C]" % progression.pathway)
	if fruit_system != null and fruit_system.has_method("get_equipped_fruit_name"):
		var fname: String = String(fruit_system.call("get_equipped_fruit_name"))
		if not fname.is_empty():
			active_skills.append("Mystic Fruit: %s" % fname)

	var passive_traits: Array[String] = []
	if progression != null:
		passive_traits.append("%s Heritage" % progression.race_name)
	if hfs != null and hfs.active_food_remaining_sec > 0.0:
		var fspec: Dictionary = hfs.get_food_spec(hfs.active_food_id)
		passive_traits.append("Well-Fed: %s (Diversity x%d)" % [String(fspec.get("name", hfs.active_food_id)), hfs.well_fed_diversity_streak])
	if not active_perfume.is_empty():
		passive_traits.append("Scent: %s (+5%% NPC Affinity)" % String(active_perfume.get("name", "")))
	if w_name != "Bare Fists":
		passive_traits.append("Armed: %s" % w_name)
	if ammo_name != "None":
		passive_traits.append("Ammo: %s" % ammo_name)
	if passive_traits.is_empty():
		passive_traits.append("Mortal Resilience")

	var cult_line: String = ""
	var msys: Node = meditation_system if meditation_system != null else (player.meditation_system if player != null else null)
	if msys != null and msys.has_method("format_cultivation_hud_line"):
		var seq: int = progression.sequence_rank if progression != null else 9
		var avail_xp: int = progression.xp if progression != null else 0
		cult_line = String(msys.call("format_cultivation_hud_line", seq, avail_xp))

	return {
		"user": user_name,
		"role": role_text,
		"title": guild_title,
		"rank": guild_rank,
		"level": lvl,
		"xp_pct": xp_pct,
		"guild": guild_name,
		"hp": hp_cur,
		"max_hp": hp_max,
		"hp_regen": hp_regen,
		"mp": mp_cur,
		"max_mp": mp_max,
		"mp_regen": mp_regen,
		"stamina_pct": stam_pct,
		"fatigue_pct": fatigue_pct,
		"state": state_label,
		"unspent_points": unspent,
		"attributes": eff_attrs,
		"metrics": metrics,
		"weapon_name": w_name,
		"armor_name": a_name,
		"ammo_name": ammo_name,
		"perfume_text": perfume_text,
		"active_skills": active_skills,
		"passive_traits": passive_traits,
		"cultivation_line": cult_line,
	}


func refresh() -> void:
	_ensure_built()
	var snap: Dictionary = _collect_telemetry_snapshot()

	_user_lbl.text = "USER  : %s" % String(snap["user"])
	_role_lbl.text = "ROLE  : %s" % String(snap["role"])
	_title_lbl.text = "TITLE : %s" % String(snap["title"])
	_rank_lbl.text = "RANK  : [ %s-CLASS ]" % String(snap["rank"])
	_level_lbl.text = "LV.   : %d (%d%%)" % [int(snap["level"]), int(snap["xp_pct"])]
	_guild_lbl.text = "GUILD : %s" % String(snap["guild"])

	var hp_ratio: float = float(snap["hp"]) / maxf(1.0, float(snap["max_hp"]))
	var mp_ratio: float = float(snap["mp"]) / maxf(1.0, float(snap["max_mp"]))
	_hp_bar_lbl.text = "HP [%s]" % _build_segmented_bar(hp_ratio, 10)
	_hp_val_lbl.text = "%d / %d   REGEN: +%.1f/s" % [int(round(float(snap["hp"]))), int(round(float(snap["max_hp"]))), float(snap["hp_regen"])]
	_mp_bar_lbl.text = "MP [%s]" % _build_segmented_bar(mp_ratio, 10)
	_mp_val_lbl.text = "%d / %d   REGEN: +%.1f/s" % [int(round(float(snap["mp"]))), int(round(float(snap["max_mp"]))), float(snap["mp_regen"])]
	_stamina_fatigue_lbl.text = "STAMINA: %d%%   |   FATIGUE: %d%%   |   STATE: %s" % [
		int(snap["stamina_pct"]), int(snap["fatigue_pct"]), String(snap["state"])
	]

	var unspent: int = int(snap["unspent_points"])
	_unspent_lbl.text = "UNSPENT POINTS: [%d]" % unspent

	var attrs: Dictionary = snap["attributes"] as Dictionary
	for k in GameCatalog.CORE_STAT_KEYS:
		var ad: Dictionary = attrs.get(k, {"base": 10, "bonus": 0, "total": 10}) as Dictionary
		var lbl: Label = _attr_value_labels.get(k, null) as Label
		if lbl != null:
			var b_val: int = int(ad.get("base", 10))
			var bonus_val: int = int(ad.get("bonus", 0))
			lbl.text = "%d (+%d)" % [b_val, bonus_val]
		var btn: Button = _attr_plus_buttons.get(k, null) as Button
		if btn != null:
			btn.disabled = unspent <= 0

	var m: Dictionary = snap["metrics"] as Dictionary
	_atk_lbl.text = "ATK POWER  : %d" % int(m.get("atk_power", 0))
	_def_lbl.text = "DEFENSE    : %d" % int(m.get("defense", 0))
	_matk_lbl.text = "MAGIC ATK  : %d" % int(m.get("magic_atk", 0))
	_crit_rate_lbl.text = "CRIT RATE  : %.1f%%" % float(m.get("crit_rate", 5.0))
	_crit_dmg_lbl.text = "CRIT DAMAGE: %.1f%%" % float(m.get("crit_damage", 150.0))
	_evasion_lbl.text = "EVASION    : %.1f%%" % float(m.get("evasion", 2.0))

	var eres: Dictionary = m.get("elemental_res", {"dark": 0, "fire": 0, "ice": 0, "light": 0}) as Dictionary
	_elem_res_lbl.text = "ELEMENTAL RES : Dark [%d%%]  Fire [%d%%]  Ice [%d%%]  Light [%d%%]" % [
		int(eres.get("dark", 0)), int(eres.get("fire", 0)), int(eres.get("ice", 0)), int(eres.get("light", 0))
	]
	_gear_summary_lbl.text = "EQUIPPED GEAR : Weapon: %s | Armor: %s | Ammo: %s" % [
		String(snap["weapon_name"]), String(snap["armor_name"]), String(snap["ammo_name"])
	]
	_perfume_lbl.text = "ACTIVE PERFUME: %s" % String(snap["perfume_text"])

	var cult_line: String = String(snap["cultivation_line"])
	_cultivation_lbl.visible = not cult_line.is_empty()
	if not cult_line.is_empty():
		_cultivation_lbl.text = cult_line

	_active_skills_lbl.text = "[ACTIVE]  %s" % ", ".join(snap["active_skills"] as Array[String])
	_passive_traits_lbl.text = "[PASSIVE] %s" % ", ".join(snap["passive_traits"] as Array[String])


func format_system_telemetry_text() -> String:
	var snap: Dictionary = _collect_telemetry_snapshot()
	var attrs: Dictionary = snap["attributes"] as Dictionary
	var m: Dictionary = snap["metrics"] as Dictionary
	var eres: Dictionary = m.get("elemental_res", {"dark": 0, "fire": 0, "ice": 0, "light": 0}) as Dictionary

	var hp_bar: String = _build_segmented_bar(float(snap["hp"]) / maxf(1.0, float(snap["max_hp"])), 10)
	var mp_bar: String = _build_segmented_bar(float(snap["mp"]) / maxf(1.0, float(snap["max_mp"])), 10)

	var _fmt_attr := func(k: String) -> String:
		var ad: Dictionary = attrs.get(k, {"base": 10, "bonus": 0}) as Dictionary
		return "%d (+%d)" % [int(ad.get("base", 10)), int(ad.get("bonus", 0))]

	var lines: Array[String] = [
		"┌─ SYSTEM // INTERFACE v4.2 ──────────────────── [ ONLINE ] ─┐",
		"│ USER  : %-22s | RANK  : [ %s-CLASS ]" % [String(snap["user"]), String(snap["rank"])],
		"│ ROLE  : %-22s | LV.   : %d (%d%%)" % [String(snap["role"]), int(snap["level"]), int(snap["xp_pct"])],
		"│ TITLE : %-22s | GUILD : %s" % [String(snap["title"]), String(snap["guild"])],
		"├─ VITAL TELEMETRY ──────────────────────────────────────────┤",
		"│ HP [%s] %d / %d  REGEN: +%.1f/s" % [hp_bar, int(round(float(snap["hp"]))), int(round(float(snap["max_hp"]))), float(snap["hp_regen"])],
		"│ MP [%s] %d / %d  REGEN: +%.1f/s" % [mp_bar, int(round(float(snap["mp"]))), int(round(float(snap["max_mp"]))), float(snap["mp_regen"])],
		"│ STAMINA: %d%%  |  FATIGUE: %d%%  |  STATE: %s" % [int(snap["stamina_pct"]), int(snap["fatigue_pct"]), String(snap["state"])],
		"├─ CORE ATTRIBUTES ─── UNSPENT POINTS: [%d] ──────────────────┤" % int(snap["unspent_points"]),
		"│ STRENGTH  : %-14s | INTELLIGENCE: %s" % [_fmt_attr.call("strength"), _fmt_attr.call("intelligence")],
		"│ AGILITY   : %-14s | WISDOM      : %s" % [_fmt_attr.call("agility"), _fmt_attr.call("wisdom")],
		"│ VITALITY  : %-14s | PERCEPTION  : %s" % [_fmt_attr.call("vitality"), _fmt_attr.call("perception")],
		"│ ENDURANCE : %-14s | LUCK        : %s" % [_fmt_attr.call("endurance"), _fmt_attr.call("luck")],
		"├─ COMBAT & AFFINITY METRICS ────────────────────────────────┤",
		"│ ATK POWER : %-14d | CRIT RATE   : %.1f%%" % [int(m.get("atk_power", 0)), float(m.get("crit_rate", 5.0))],
		"│ DEFENSE   : %-14d | CRIT DAMAGE : %.1f%%" % [int(m.get("defense", 0)), float(m.get("crit_damage", 150.0))],
		"│ MAGIC ATK : %-14d | EVASION     : %.1f%%" % [int(m.get("magic_atk", 0)), float(m.get("evasion", 2.0))],
		"│ ELEMENTAL RES : Dark [%d%%]  Fire [%d%%]  Ice [%d%%]  Light [%d%%]" % [
			int(eres.get("dark", 0)), int(eres.get("fire", 0)), int(eres.get("ice", 0)), int(eres.get("light", 0))
		],
		"│ EQUIPPED GEAR : Weapon: %s | Armor: %s | Ammo: %s" % [String(snap["weapon_name"]), String(snap["armor_name"]), String(snap["ammo_name"])],
		"│ ACTIVE PERFUME: %s" % String(snap["perfume_text"]),
	]
	if not String(snap["cultivation_line"]).is_empty():
		lines.append("│ %s" % String(snap["cultivation_line"]))
	lines.append("├─ EQUIPPED SKILLS & TRAITS ─────────────────────────────────┤")
	lines.append("│ [ACTIVE]  %s" % ", ".join(snap["active_skills"] as Array[String]))
	lines.append("│ [PASSIVE] %s" % ", ".join(snap["passive_traits"] as Array[String]))
	lines.append("└────────────────────────────────────────────────────────────┘")
	return "\n".join(lines)
