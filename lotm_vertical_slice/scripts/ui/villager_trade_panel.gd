class_name VillagerTradePanel
extends PanelContainer

## Victorian-occult Villager Profession & Trading Panel for Legends of the Taros.
## Matches TarosUITheme Cinzel/Lato styling — shows NPC name, profession badge,
## tier/XP progress bar, reputation discount/penalty, buy/sell trade rows with
## stock badges, locked higher-tier previews, and Trade action buttons.

signal panel_closed()
signal trade_executed(npc_id: String, offer_id: String, result: Dictionary)

var trade_system: VillagerTradeSystem = null
var dialogue_sys: Node = null
var active_npc_id: String = ""

var _name_lbl: Label
var _prof_badge: Label
var _prof_panel: PanelContainer
var _ws_warning_lbl: Label
var _lock_lbl: Label
var _tier_lbl: Label
var _xp_bar: ProgressBar
var _xp_val_lbl: Label
var _rep_lbl: Label
var _gold_lbl: Label
var _rows_vbox: VBoxContainer
var _feedback_lbl: Label
var _restock_btn: Button
var _close_btn: Button


func _init() -> void:
	name = "VillagerTradePanel"
	visible = false
	custom_minimum_size = Vector2(560, 480)
	_build_ui()


func bind_dialogue_system(ds: Node) -> void:
	dialogue_sys = ds


func _trigger_npc_voice(npc_id: String, event_type: String) -> void:
	if dialogue_sys == null or not dialogue_sys.has_method("play_npc_interaction_voice"):
		return
	var role: String = "villager"
	if trade_system != null and not npc_id.is_empty():
		var v: Dictionary = trade_system.get_villager(npc_id)
		if not v.is_empty():
			role = String(v.get("profession", "villager"))
	dialogue_sys.call("play_npc_interaction_voice", npc_id, role, event_type)


func bind_trade_system(sys: VillagerTradeSystem) -> void:
	trade_system = sys
	if trade_system != null:
		if not trade_system.trade_completed.is_connected(_on_trade_completed):
			trade_system.trade_completed.connect(_on_trade_completed)
		if not trade_system.profession_changed.is_connected(_on_profession_changed):
			trade_system.profession_changed.connect(_on_profession_changed)
		if not trade_system.reputation_changed.is_connected(_on_reputation_changed):
			trade_system.reputation_changed.connect(_on_reputation_changed)
		if not trade_system.villager_theft_reacted.is_connected(_on_theft_reacted):
			trade_system.villager_theft_reacted.connect(_on_theft_reacted)


func open_for_villager(npc_id: String) -> void:
	active_npc_id = npc_id
	visible = true
	_feedback_lbl.text = ""
	_trigger_npc_voice(npc_id, "greet")
	refresh()


func close_panel() -> void:
	visible = false
	active_npc_id = ""
	emit_signal("panel_closed")


func show_preview_snapshot(npc_id: String, message: String = "") -> void:
	open_for_villager(npc_id)
	if not message.is_empty():
		_feedback_lbl.text = message
		_feedback_lbl.add_theme_color_override("font_color", TarosUITheme.COLOR_BRASS_BRIGHT)


func _build_ui() -> void:
	var outer_style := StyleBoxFlat.new()
	outer_style.bg_color = Color(0.06, 0.07, 0.10, 0.96)
	outer_style.border_color = TarosUITheme.COLOR_BRASS
	outer_style.set_border_width_all(2)
	outer_style.set_corner_radius_all(TarosUITheme.RADIUS_LG)
	outer_style.set_content_margin_all(16)
	add_theme_stylebox_override("panel", outer_style)

	var root_vbox := VBoxContainer.new()
	root_vbox.add_theme_constant_override("separation", 10)
	add_child(root_vbox)

	# --- Header Row: NPC Name + Profession Badge + Close Button ---
	var header_hb := HBoxContainer.new()
	header_hb.add_theme_constant_override("separation", 10)
	root_vbox.add_child(header_hb)

	var title_vb := VBoxContainer.new()
	title_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_vb.add_theme_constant_override("separation", 3)
	header_hb.add_child(title_vb)

	var name_row := HBoxContainer.new()
	name_row.add_theme_constant_override("separation", 8)
	title_vb.add_child(name_row)

	_name_lbl = Label.new()
	_name_lbl.text = "Villager Merchant"
	TarosUITheme.apply_display_font(_name_lbl, 20, TarosUITheme.COLOR_BRASS_BRIGHT)
	name_row.add_child(_name_lbl)

	_prof_panel = PanelContainer.new()
	var badge_sb := StyleBoxFlat.new()
	badge_sb.bg_color = TarosUITheme.COLOR_ELEVATED
	badge_sb.border_color = TarosUITheme.COLOR_BRASS
	badge_sb.set_border_width_all(1)
	badge_sb.set_corner_radius_all(10)
	badge_sb.set_content_margin_all(4)
	badge_sb.content_margin_left = 10
	badge_sb.content_margin_right = 10
	_prof_panel.add_theme_stylebox_override("panel", badge_sb)
	name_row.add_child(_prof_panel)

	_prof_badge = Label.new()
	_prof_badge.text = "Villager"
	TarosUITheme.apply_bold_font(_prof_badge, 12, TarosUITheme.COLOR_PARCHMENT)
	_prof_panel.add_child(_prof_badge)

	_ws_warning_lbl = Label.new()
	_ws_warning_lbl.text = ""
	_ws_warning_lbl.visible = false
	TarosUITheme.apply_bold_font(_ws_warning_lbl, 11, TarosUITheme.COLOR_CRIMSON_BRIGHT)
	title_vb.add_child(_ws_warning_lbl)

	_close_btn = Button.new()
	_close_btn.text = "×"
	_close_btn.custom_minimum_size = Vector2(36, 36)
	_style_button(_close_btn, TarosUITheme.COLOR_SLATE, TarosUITheme.COLOR_BRASS)
	_close_btn.pressed.connect(close_panel)
	header_hb.add_child(_close_btn)

	# --- Tier & XP Progress Bar ---
	var tier_box := PanelContainer.new()
	var tb_sb := StyleBoxFlat.new()
	tb_sb.bg_color = TarosUITheme.COLOR_SLATE
	tb_sb.border_color = Color(0.40, 0.34, 0.22, 0.85)
	tb_sb.set_border_width_all(1)
	tb_sb.set_corner_radius_all(TarosUITheme.RADIUS_MD)
	tb_sb.set_content_margin_all(8)
	tier_box.add_theme_stylebox_override("panel", tb_sb)
	root_vbox.add_child(tier_box)

	var tier_vb := VBoxContainer.new()
	tier_vb.add_theme_constant_override("separation", 4)
	tier_box.add_child(tier_vb)

	var tier_top := HBoxContainer.new()
	tier_vb.add_child(tier_top)

	_tier_lbl = Label.new()
	_tier_lbl.text = "Tier 1 · Novice"
	_tier_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	TarosUITheme.apply_bold_font(_tier_lbl, 13, TarosUITheme.COLOR_PARCHMENT)
	tier_top.add_child(_tier_lbl)

	_lock_lbl = Label.new()
	_lock_lbl.text = ""
	_apply_body_font(_lock_lbl, 11, TarosUITheme.COLOR_TEXT_SECONDARY)
	tier_top.add_child(_lock_lbl)

	var xp_hb := HBoxContainer.new()
	xp_hb.add_theme_constant_override("separation", 8)
	tier_vb.add_child(xp_hb)

	_xp_bar = ProgressBar.new()
	_xp_bar.min_value = 0.0
	_xp_bar.max_value = 100.0
	_xp_bar.value = 0.0
	_xp_bar.show_percentage = false
	_xp_bar.custom_minimum_size = Vector2(0, 10)
	_xp_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var bg_sb := StyleBoxFlat.new()
	bg_sb.bg_color = Color(0.08, 0.09, 0.13, 1.0)
	bg_sb.set_corner_radius_all(4)
	var fill_sb := StyleBoxFlat.new()
	fill_sb.bg_color = TarosUITheme.COLOR_BRASS
	fill_sb.set_corner_radius_all(4)
	_xp_bar.add_theme_stylebox_override("background", bg_sb)
	_xp_bar.add_theme_stylebox_override("fill", fill_sb)
	xp_hb.add_child(_xp_bar)

	_xp_val_lbl = Label.new()
	_xp_val_lbl.text = "0 / 10 XP"
	_apply_body_font(_xp_val_lbl, 11, TarosUITheme.COLOR_TEXT_SECONDARY)
	xp_hb.add_child(_xp_val_lbl)

	# --- Reputation & Gold Status Strip ---
	var status_hb := HBoxContainer.new()
	status_hb.add_theme_constant_override("separation", 12)
	root_vbox.add_child(status_hb)

	_rep_lbl = Label.new()
	_rep_lbl.text = "Reputation: 0 (Standard Prices)"
	_rep_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	TarosUITheme.apply_bold_font(_rep_lbl, 12, TarosUITheme.COLOR_TEXT_SECONDARY)
	status_hb.add_child(_rep_lbl)

	_gold_lbl = Label.new()
	_gold_lbl.text = "Gold: 150 £"
	TarosUITheme.apply_bold_font(_gold_lbl, 13, TarosUITheme.COLOR_BRASS_BRIGHT)
	status_hb.add_child(_gold_lbl)

	var sep := HSeparator.new()
	root_vbox.add_child(sep)

	# --- Scrollable Trade Offers ---
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.custom_minimum_size = Vector2(0, 260)
	root_vbox.add_child(scroll)

	_rows_vbox = VBoxContainer.new()
	_rows_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_rows_vbox.add_theme_constant_override("separation", 6)
	scroll.add_child(_rows_vbox)

	# --- Footer: Feedback Banner + Restock Helper ---
	var footer_hb := HBoxContainer.new()
	footer_hb.add_theme_constant_override("separation", 8)
	root_vbox.add_child(footer_hb)

	_feedback_lbl = Label.new()
	_feedback_lbl.text = ""
	_feedback_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_feedback_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_apply_body_font(_feedback_lbl, 12, TarosUITheme.COLOR_EMERALD)
	footer_hb.add_child(_feedback_lbl)

	_restock_btn = Button.new()
	_restock_btn.text = "Wait for Restock"
	_restock_btn.visible = false
	_style_button(_restock_btn, TarosUITheme.COLOR_ELEVATED, TarosUITheme.COLOR_BRASS)
	_restock_btn.pressed.connect(_on_restock_pressed)
	footer_hb.add_child(_restock_btn)


func refresh() -> void:
	if trade_system == null or active_npc_id.is_empty():
		return
	var v: Dictionary = trade_system.get_villager(active_npc_id)
	if v.is_empty():
		_name_lbl.text = "Unknown Villager"
		return

	_name_lbl.text = String(v.get("name", active_npc_id))
	var prof: String = String(v.get("profession", "unemployed"))
	var pmeta: Dictionary = trade_system.get_profession_meta(prof)
	var p_col: Color = pmeta.get("color", TarosUITheme.COLOR_BRASS) as Color
	_prof_badge.text = String(pmeta.get("label", "Villager")).to_upper()
	_prof_badge.add_theme_color_override("font_color", p_col)
	var badge_sb := StyleBoxFlat.new()
	badge_sb.bg_color = Color(p_col.r * 0.18, p_col.g * 0.18, p_col.b * 0.18, 0.92)
	badge_sb.border_color = p_col
	badge_sb.set_border_width_all(1)
	badge_sb.set_corner_radius_all(10)
	badge_sb.set_content_margin_all(4)
	badge_sb.content_margin_left = 10
	badge_sb.content_margin_right = 10
	_prof_panel.add_theme_stylebox_override("panel", badge_sb)

	var needs_ws: bool = bool(v.get("needs_workstation", false))
	_ws_warning_lbl.visible = needs_ws or prof == "unemployed"
	if prof == "unemployed":
		_ws_warning_lbl.text = "Place a Job Workstation nearby to assign a profession."
		_ws_warning_lbl.add_theme_color_override("font_color", TarosUITheme.COLOR_TEXT_SECONDARY)
	elif needs_ws:
		var ws_label: String = String(pmeta.get("workstation", "workstation")).replace("_", " ").capitalize()
		_ws_warning_lbl.text = "WORKSTATION MISSING (%s) — Restocking paused!" % ws_label
		_ws_warning_lbl.add_theme_color_override("font_color", TarosUITheme.COLOR_CRIMSON_BRIGHT)

	var t_info: Dictionary = trade_system.get_tier_info(int(v.get("trade_xp", 0)))
	_tier_lbl.text = "Tier %d · %s" % [int(t_info["tier"]), String(t_info["name"])]
	_xp_bar.value = float(t_info["progress"]) * 100.0
	if bool(t_info["is_max"]):
		_xp_val_lbl.text = "%d XP (MAX)" % int(t_info["xp"])
	else:
		_xp_val_lbl.text = "%d / %d XP" % [int(t_info["xp"]), int(t_info["next_min_xp"])]

	var is_locked: bool = bool(v.get("profession_locked", false))
	_lock_lbl.text = "Profession Locked" if is_locked else "Flexible (Unbound)"
	_lock_lbl.add_theme_color_override("font_color", TarosUITheme.COLOR_BRASS if is_locked else TarosUITheme.COLOR_TEXT_SECONDARY)

	var rep: int = trade_system.get_reputation(active_npc_id)
	var mod_lbl: String = trade_system.get_reputation_modifier_label(active_npc_id)
	_rep_lbl.text = "Reputation: %d (%s)" % [rep, mod_lbl]
	if rep > 0:
		_rep_lbl.add_theme_color_override("font_color", TarosUITheme.COLOR_EMERALD)
	elif rep < 0:
		_rep_lbl.add_theme_color_override("font_color", TarosUITheme.COLOR_CRIMSON_BRIGHT)
	else:
		_rep_lbl.add_theme_color_override("font_color", TarosUITheme.COLOR_TEXT_SECONDARY)

	_gold_lbl.text = "Gold: %d £" % trade_system.get_player_gold()

	# Rebuild trade offer rows
	for c in _rows_vbox.get_children():
		c.queue_free()

	var offers: Array[Dictionary] = trade_system.get_offers_for_villager(active_npc_id, true)
	if offers.is_empty():
		var empty_lbl := Label.new()
		empty_lbl.text = "This villager has no trades yet. Place a nearby Forge, Alembic, Loom, Masonry Wheel, Shipwright Bench, or Runic Table."
		empty_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_apply_body_font(empty_lbl, 13, TarosUITheme.COLOR_TEXT_SECONDARY)
		_rows_vbox.add_child(empty_lbl)
		return

	var any_out_of_stock: bool = false
	for offer in offers:
		var remaining: int = int(offer.get("remaining_stock", 0))
		if remaining <= 0 and not bool(offer.get("locked", false)):
			any_out_of_stock = true
		_rows_vbox.add_child(_build_offer_row(offer))
	_restock_btn.visible = any_out_of_stock and not needs_ws


func _build_offer_row(offer: Dictionary) -> Control:
	var row_panel := PanelContainer.new()
	var is_locked: bool = bool(offer.get("locked", false))
	var remaining: int = int(offer.get("remaining_stock", 0))
	var max_st: int = int(offer.get("max_stock", 6))
	var mode: String = String(offer.get("mode", "buy"))
	var eff_gold: int = int(offer.get("effective_gold_cost", 0))
	var gold_reward: int = int(offer.get("gold_reward", 0))
	var oid: String = String(offer.get("id", ""))

	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.10, 0.12, 0.16, 0.90) if not is_locked else Color(0.08, 0.09, 0.12, 0.58)
	sb.border_color = Color(0.32, 0.28, 0.20, 0.72) if not is_locked else Color(0.22, 0.22, 0.26, 0.45)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(TarosUITheme.RADIUS_MD)
	sb.set_content_margin_all(8)
	row_panel.add_theme_stylebox_override("panel", sb)

	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 10)
	row_panel.add_child(hb)

	# BUY/SELL + Tier pill
	var tag_lbl := Label.new()
	tag_lbl.text = "%s\nT%d" % [mode.to_upper(), int(offer.get("tier", 1))]
	tag_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tag_lbl.custom_minimum_size = Vector2(46, 0)
	var tag_col: Color = TarosUITheme.COLOR_EMERALD if mode == "buy" else TarosUITheme.COLOR_BRASS_BRIGHT
	if is_locked:
		tag_col = TarosUITheme.COLOR_TEXT_DISABLED
	TarosUITheme.apply_bold_font(tag_lbl, 11, tag_col)
	hb.add_child(tag_lbl)

	# Title + Description + Cost
	var info_vb := VBoxContainer.new()
	info_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info_vb.add_theme_constant_override("separation", 2)
	hb.add_child(info_vb)

	var title_lbl := Label.new()
	title_lbl.text = String(offer.get("title", oid))
	TarosUITheme.apply_bold_font(title_lbl, 13, TarosUITheme.COLOR_PARCHMENT if not is_locked else TarosUITheme.COLOR_TEXT_DISABLED)
	info_vb.add_child(title_lbl)

	var sub_text: String = String(offer.get("desc", ""))
	if is_locked:
		var req_t: int = int(offer.get("tier", 1))
		sub_text = "Unlocks at Tier %d (%s)" % [req_t, _tier_name(req_t)]
	elif mode == "buy":
		var cost_parts: Array[String] = []
		if eff_gold > 0:
			cost_parts.append("%d £" % eff_gold)
		var req_mats: Dictionary = offer.get("input_materials", {})
		for mn in req_mats.keys():
			cost_parts.append("%dx %s" % [int(req_mats[mn]), String(mn)])
		sub_text = "Cost: %s  ·  %s" % [", ".join(cost_parts), sub_text]
	else:
		sub_text = "Earn: +%d £  ·  %s" % [gold_reward, sub_text]

	var sub_lbl := Label.new()
	sub_lbl.text = sub_text
	_apply_body_font(sub_lbl, 11, TarosUITheme.COLOR_TEXT_SECONDARY if not is_locked else TarosUITheme.COLOR_TEXT_DISABLED)
	info_vb.add_child(sub_lbl)

	# Stock Badge
	var stock_lbl := Label.new()
	if is_locked:
		stock_lbl.text = "LOCKED"
		TarosUITheme.apply_bold_font(stock_lbl, 11, TarosUITheme.COLOR_TEXT_DISABLED)
	elif remaining <= 0:
		stock_lbl.text = "OUT"
		TarosUITheme.apply_bold_font(stock_lbl, 11, TarosUITheme.COLOR_CRIMSON_BRIGHT)
	else:
		stock_lbl.text = "%d/%d" % [remaining, max_st]
		TarosUITheme.apply_bold_font(stock_lbl, 11, TarosUITheme.COLOR_TEXT_SECONDARY)
	stock_lbl.custom_minimum_size = Vector2(50, 0)
	stock_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	hb.add_child(stock_lbl)

	# Trade Button
	var btn := Button.new()
	btn.text = "Trade"
	btn.custom_minimum_size = Vector2(72, 34)
	var afford: Dictionary = trade_system.can_afford_offer(active_npc_id, offer) if (trade_system != null and not is_locked) else {"ok": false}
	var can_trade: bool = (not is_locked) and (remaining > 0) and bool(afford.get("ok", false))
	btn.disabled = not can_trade
	_style_button(btn, TarosUITheme.COLOR_ELEVATED if can_trade else TarosUITheme.COLOR_SLATE, TarosUITheme.COLOR_BRASS if can_trade else Color(0.28, 0.28, 0.32))
	btn.pressed.connect(func() -> void: _on_trade_clicked(oid))
	hb.add_child(btn)

	return row_panel


func _apply_body_font(lbl: Label, size_px: int = 12, col: Color = TarosUITheme.COLOR_PARCHMENT) -> void:
	if lbl == null:
		return
	var f: Font = TarosUITheme.get_body_font()
	if f != null:
		lbl.add_theme_font_override("font", f)
	lbl.add_theme_font_size_override("font_size", size_px)
	lbl.add_theme_color_override("font_color", col)


func _tier_name(tier_num: int) -> String:
	for t in VillagerTradeSystem.PROFESSION_TIERS:
		if int(t["tier"]) == tier_num:
			return String(t["name"])
	return "Master"


func _style_button(btn: Button, bg: Color, border: Color) -> void:
	var n := StyleBoxFlat.new()
	n.bg_color = bg
	n.border_color = border
	n.set_border_width_all(1)
	n.set_corner_radius_all(TarosUITheme.RADIUS_SM)
	btn.add_theme_stylebox_override("normal", n)
	var h := n.duplicate() as StyleBoxFlat
	h.bg_color = bg.lightened(0.14)
	h.border_color = TarosUITheme.COLOR_BRASS_BRIGHT
	btn.add_theme_stylebox_override("hover", h)
	var d := n.duplicate() as StyleBoxFlat
	d.bg_color = Color(0.10, 0.11, 0.14, 0.55)
	d.border_color = Color(0.28, 0.28, 0.32, 0.45)
	btn.add_theme_stylebox_override("disabled", d)
	var bf: Font = TarosUITheme.get_bold_font()
	if bf != null:
		btn.add_theme_font_override("font", bf)
	btn.add_theme_font_size_override("font_size", 12)
	btn.add_theme_color_override("font_color", TarosUITheme.COLOR_PARCHMENT)
	btn.add_theme_color_override("font_disabled_color", TarosUITheme.COLOR_TEXT_DISABLED)


func _on_trade_clicked(offer_id: String) -> void:
	if trade_system == null or active_npc_id.is_empty():
		return
	var res: Dictionary = trade_system.execute_trade(active_npc_id, offer_id)
	if bool(res.get("ok", false)):
		_trigger_npc_voice(active_npc_id, "trade")
		var msg: String = "Traded: %s (+%d XP)" % [String(res.get("title", offer_id)), int(res.get("xp_gained", 0))]
		if bool(res.get("leveled_up", false)):
			msg += " — TIER UP: %s!" % String(res.get("tier_name", ""))
		_feedback_lbl.text = msg
		_feedback_lbl.add_theme_color_override("font_color", TarosUITheme.COLOR_EMERALD)
	else:
		_feedback_lbl.text = String(res.get("reason", "Trade failed"))
		_feedback_lbl.add_theme_color_override("font_color", TarosUITheme.COLOR_CRIMSON_BRIGHT)
	emit_signal("trade_executed", active_npc_id, offer_id, res)
	refresh()


func _on_restock_pressed() -> void:
	if trade_system == null:
		return
	var n: int = trade_system.restock_all_villagers(true)
	_feedback_lbl.text = "Restocked %d village merchants at their workstations." % n
	_feedback_lbl.add_theme_color_override("font_color", TarosUITheme.COLOR_BRASS_BRIGHT)
	refresh()


func _on_trade_completed(_npc_id: String, _offer_id: String, _res: Dictionary) -> void:
	if visible and _npc_id == active_npc_id:
		refresh()


func _on_profession_changed(npc_id: String, _old_p: String, _new_p: String) -> void:
	if visible and npc_id == active_npc_id:
		refresh()


func _on_reputation_changed(_npc_id: String, _new_rep: int, _delta: int, _reason: String) -> void:
	if visible:
		refresh()


func _on_theft_reacted(npc_id: String, _ws_id: String, reaction_text: String) -> void:
	if visible and npc_id == active_npc_id:
		_trigger_npc_voice(npc_id, "theft")
		_feedback_lbl.text = reaction_text
		_feedback_lbl.add_theme_color_override("font_color", TarosUITheme.COLOR_CRIMSON_BRIGHT)
		refresh()
