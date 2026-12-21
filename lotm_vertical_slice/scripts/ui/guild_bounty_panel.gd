class_name GuildBountyPanel
extends PanelContainer

## Taros Adventurers' & Ascendants' Guild Bounty Board Modal.
## Dark-slate & brass-gold modal styled via TarosUITheme, wired live to GuildSystem.
## Reachable via [E] on Guildmaster Voss / Guild Receptionist or the Top Modal Nav Strip.

signal closed()
signal bounty_accepted_ui(bounty_id: String)
signal bounty_claimed_ui(bounty_id: String, reward: Dictionary)

var guild_system: GuildSystem = null
var progression: ProgressionSystem = null
var combat_system: Node = null
var job_crafting_system: Node = null
var active_npc_id: String = ""

var _built: bool = false
var _title_lbl: Label
var _rank_badge_lbl: Label
var _gp_lbl: Label
var _discount_lbl: Label
var _briefing_lbl: Label
var _status_lbl: Label
var _active_list: VBoxContainer
var _available_list: VBoxContainer
var _active_header_lbl: Label
var _available_header_lbl: Label

var _accept_buttons: Dictionary = {}
var _claim_buttons: Dictionary = {}


func _ready() -> void:
	_build_ui()


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ESCAPE:
			close_panel()
			get_viewport().set_input_as_handled()


func bind_system(p_guild: GuildSystem, p_combat: Node = null, p_job_crafting: Node = null) -> void:
	guild_system = p_guild
	combat_system = p_combat
	job_crafting_system = p_job_crafting
	if guild_system != null:
		if not guild_system.bounty_accepted.is_connected(_on_guild_changed):
			guild_system.bounty_accepted.connect(_on_guild_changed)
		if not guild_system.bounty_progress_updated.is_connected(_on_guild_progress_changed):
			guild_system.bounty_progress_updated.connect(_on_guild_progress_changed)
		if not guild_system.bounty_reward_claimed.is_connected(_on_guild_reward_claimed):
			guild_system.bounty_reward_claimed.connect(_on_guild_reward_claimed)
		if not guild_system.rank_promoted.is_connected(_on_rank_promoted):
			guild_system.rank_promoted.connect(_on_rank_promoted)
	if _built:
		refresh()


func _is_reduced_motion() -> bool:
	var p: Node = get_parent()
	if p != null and "settings_system" in p:
		var ss: Variant = p.get("settings_system")
		if ss != null and "reduced_motion" in ss:
			return bool(ss.get("reduced_motion"))
	return false


func open_panel(npc_id: String = "") -> void:
	if not _built:
		_build_ui()
	active_npc_id = npc_id
	refresh()
	TarosUITheme.animate_modal_open(self, _is_reduced_motion())
	TarosUITheme.focus_first_interactive(self)


func close_panel() -> void:
	TarosUITheme.animate_modal_close(self, _is_reduced_motion())
	closed.emit()


func _on_guild_changed(_a: Variant = null, _b: Variant = null) -> void:
	if visible:
		refresh()


func _on_guild_progress_changed(_bid: String, _p: int, _t: int, _r: bool) -> void:
	if visible:
		refresh()


func _on_guild_reward_claimed(_bid: String, _gp: int, _gold: int, _items: Array) -> void:
	if visible:
		refresh()


func _on_rank_promoted(old_rank: String, new_rank: String, crest_title: String, _discount: float) -> void:
	if _status_lbl != null:
		_status_lbl.text = "RANK PROMOTION! %s -> %s (%s)" % [old_rank, new_rank, crest_title]
		_status_lbl.add_theme_color_override("font_color", TarosUITheme.COLOR_BRASS_BRIGHT)
	if visible:
		refresh()


func accept_bounty_by_id(bounty_id: String) -> Dictionary:
	if guild_system == null:
		return {"ok": false, "reason": "no_guild_system"}
	var res: Dictionary = guild_system.accept_bounty(bounty_id)
	if bool(res.get("ok", false)):
		var def: Dictionary = guild_system.get_bounty_definition(bounty_id)
		_set_status("Accepted contract: %s" % String(def.get("title", bounty_id)), TarosUITheme.COLOR_EMERALD)
		bounty_accepted_ui.emit(bounty_id)
	else:
		_set_status("Cannot accept bounty: %s" % String(res.get("reason", "unavailable")), TarosUITheme.COLOR_CRIMSON_BRIGHT)
	refresh()
	return res


func claim_bounty_by_id(bounty_id: String) -> Dictionary:
	if guild_system == null:
		return {"ok": false, "reason": "no_guild_system"}
	var res: Dictionary = guild_system.claim_reward(bounty_id)
	if bool(res.get("ok", false)):
		var gp: int = int(res.get("gp_awarded", 0))
		var gold: int = int(res.get("gold_awarded", 0))
		var items: Array = res.get("items", []) as Array
		var prog_ref: ProgressionSystem = progression
		if prog_ref == null and get_parent() != null and get_parent().get("progression") is ProgressionSystem:
			prog_ref = get_parent().get("progression") as ProgressionSystem
		if prog_ref != null and gold > 0:
			prog_ref.gold_pounds += gold
			prog_ref.stats_changed.emit()
		if combat_system != null and combat_system.has_method("add_material"):
			for it in items:
				combat_system.call("add_material", String(it), 1)
		var promo_str: String = ""
		if bool(res.get("promoted", false)):
			promo_str = " · PROMOTED TO RANK %s!" % String(res.get("new_rank", ""))
		_set_status("Claimed +%d gp, +%d Gold%s" % [gp, gold, promo_str], TarosUITheme.COLOR_BRASS_BRIGHT)
		bounty_claimed_ui.emit(bounty_id, res)
	else:
		_set_status("Not ready to claim (%s)" % String(res.get("reason", "incomplete")), TarosUITheme.COLOR_TEXT_SECONDARY)
	refresh()
	return res


func get_accept_button(bounty_id: String) -> Button:
	return _accept_buttons.get(bounty_id, null) as Button


func get_claim_button(bounty_id: String) -> Button:
	return _claim_buttons.get(bounty_id, null) as Button


func _set_status(msg: String, col: Color) -> void:
	if _status_lbl != null:
		_status_lbl.text = msg
		_status_lbl.add_theme_color_override("font_color", col)


func _build_ui() -> void:
	if _built:
		return
	_built = true
	name = "GuildBountyPanel"
	visible = false
	custom_minimum_size = Vector2(920, 560)
	anchor_left = 0.5
	anchor_top = 0.5
	anchor_right = 0.5
	anchor_bottom = 0.5
	offset_left = -460.0
	offset_top = -280.0
	offset_right = 460.0
	offset_bottom = 280.0

	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.07, 0.08, 0.11, 0.96)
	bg.border_color = TarosUITheme.COLOR_BRASS
	bg.set_border_width_all(2)
	bg.set_corner_radius_all(8)
	bg.set_content_margin_all(14)
	add_theme_stylebox_override("panel", bg)

	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 10)
	add_child(root)

	# --- Header ---
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 12)
	root.add_child(header)

	_title_lbl = Label.new()
	_title_lbl.name = "GuildTitleLabel"
	_title_lbl.text = "TAROS ADVENTURERS' & ASCENDANTS' GUILD"
	_title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	TarosUITheme.apply_display_font(_title_lbl, 19, TarosUITheme.COLOR_BRASS_BRIGHT)
	header.add_child(_title_lbl)

	_rank_badge_lbl = _make_badge("Rank F", TarosUITheme.COLOR_BRASS_BRIGHT)
	_rank_badge_lbl.name = "GuildRankBadge"
	header.add_child(_rank_badge_lbl)

	_gp_lbl = _make_badge("0 gp", TarosUITheme.COLOR_CYAN)
	_gp_lbl.name = "GuildPointsLabel"
	header.add_child(_gp_lbl)

	_discount_lbl = _make_badge("0% Shop Discount", TarosUITheme.COLOR_EMERALD)
	_discount_lbl.name = "GuildDiscountLabel"
	header.add_child(_discount_lbl)

	var close_btn := Button.new()
	close_btn.name = "GuildCloseButton"
	close_btn.text = "Close [Esc]"
	close_btn.custom_minimum_size = Vector2(104, 32)
	close_btn.pressed.connect(close_panel)
	header.add_child(close_btn)

	# --- NPC Briefing Banner ---
	var brief_box := PanelContainer.new()
	var bsb := StyleBoxFlat.new()
	bsb.bg_color = Color(0.11, 0.13, 0.18, 0.92)
	bsb.border_color = Color(0.55, 0.44, 0.22, 0.75)
	bsb.set_border_width_all(1)
	bsb.set_corner_radius_all(6)
	bsb.set_content_margin_all(8)
	brief_box.add_theme_stylebox_override("panel", bsb)
	root.add_child(brief_box)

	_briefing_lbl = Label.new()
	_briefing_lbl.name = "GuildBriefingLabel"
	_briefing_lbl.text = "Taros Guildhall Board — Accept Town-to-Wilderness contracts to earn Guild Points (gp), rise from Rank F to S, and unlock guild discounts."
	_briefing_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	TarosUITheme.apply_bold_font(_briefing_lbl, 12, TarosUITheme.COLOR_PARCHMENT)
	brief_box.add_child(_briefing_lbl)

	# --- Main Split: Active Contracts (Left) | Available Bounties (Right) ---
	var split := HBoxContainer.new()
	split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	split.add_theme_constant_override("separation", 12)
	root.add_child(split)

	var active_panel := _make_column_panel("Active Contracts (0)")
	active_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	active_panel.size_flags_stretch_ratio = 0.95
	_active_header_lbl = active_panel.get_child(0).get_child(0) as Label
	split.add_child(active_panel)

	var active_scroll := ScrollContainer.new()
	active_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	active_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	active_panel.get_child(0).add_child(active_scroll)

	var active_margin := MarginContainer.new()
	active_margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	active_margin.add_theme_constant_override("margin_right", 14)
	active_scroll.add_child(active_margin)

	_active_list = VBoxContainer.new()
	_active_list.name = "ActiveBountyList"
	_active_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_active_list.add_theme_constant_override("separation", 8)
	active_margin.add_child(_active_list)

	var avail_panel := _make_column_panel("Available Town-to-Wilderness Bounties (0)")
	avail_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	avail_panel.size_flags_stretch_ratio = 1.25
	_available_header_lbl = avail_panel.get_child(0).get_child(0) as Label
	split.add_child(avail_panel)

	var avail_scroll := ScrollContainer.new()
	avail_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	avail_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	avail_panel.get_child(0).add_child(avail_scroll)

	var avail_margin := MarginContainer.new()
	avail_margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	avail_margin.add_theme_constant_override("margin_right", 14)
	avail_scroll.add_child(avail_margin)

	_available_list = VBoxContainer.new()
	_available_list.name = "AvailableBountyList"
	_available_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_available_list.add_theme_constant_override("separation", 8)
	avail_margin.add_child(_available_list)

	# --- Footer ---
	var footer := HBoxContainer.new()
	footer.add_theme_constant_override("separation", 10)
	root.add_child(footer)

	_status_lbl = Label.new()
	_status_lbl.name = "GuildStatusLabel"
	_status_lbl.text = "Select a contract to begin. Progress updates automatically as you craft, gather, and hunt."
	_status_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	TarosUITheme.apply_bold_font(_status_lbl, 12, TarosUITheme.COLOR_TEXT_SECONDARY)
	footer.add_child(_status_lbl)


func _make_badge(text_val: String, col: Color) -> Label:
	var lbl := Label.new()
	lbl.text = text_val
	TarosUITheme.apply_bold_font(lbl, 12, col)
	return lbl


func _make_column_panel(title_text: String) -> PanelContainer:
	var p := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.11, 0.12, 0.17, 0.92)
	sb.border_color = Color(0.45, 0.37, 0.20, 0.85)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(6)
	sb.set_content_margin_all(10)
	p.add_theme_stylebox_override("panel", sb)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	p.add_child(v)

	var lbl := Label.new()
	lbl.text = title_text
	TarosUITheme.apply_bold_font(lbl, 13, TarosUITheme.COLOR_BRASS_BRIGHT)
	v.add_child(lbl)
	return p


func refresh() -> void:
	if not _built:
		return
	if guild_system == null:
		return

	var rank_code: String = guild_system.get_rank()
	var crest: String = guild_system.get_crest_title()
	var gp: int = guild_system.get_guild_points()
	var disc_pct: int = int(round(guild_system.get_shop_discount() * 100.0))

	_rank_badge_lbl.text = "Rank %s · %s" % [rank_code, crest]
	_gp_lbl.text = "%d gp" % gp
	_discount_lbl.text = "%d%% Shop Discount" % disc_pct

	if not active_npc_id.is_empty():
		_briefing_lbl.text = guild_system.get_npc_briefing(active_npc_id)
	else:
		_briefing_lbl.text = guild_system.get_npc_briefing(GuildSystem.RECEPTIONIST_NPC_ID)

	_rebuild_active_list()
	_rebuild_available_list()


func _rebuild_active_list() -> void:
	for c in _active_list.get_children():
		c.queue_free()
	_claim_buttons.clear()

	var actives: Array[Dictionary] = guild_system.get_active_bounties()
	_active_header_lbl.text = "Active Contracts (%d)" % actives.size()
	if actives.is_empty():
		var empty_lbl := Label.new()
		empty_lbl.text = "No active bounties. Accept a contract from the board on the right."
		empty_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		TarosUITheme.apply_bold_font(empty_lbl, 12, TarosUITheme.COLOR_TEXT_SECONDARY)
		_active_list.add_child(empty_lbl)
		return

	for b in actives:
		var bid: String = String(b.get("id", ""))
		var def: Dictionary = guild_system.get_bounty_definition(bid)
		var prog: int = int(b.get("progress", 0))
		var target: int = maxi(1, int(b.get("target", 1)))
		var ready: bool = bool(b.get("ready_to_claim", false))

		var card := _make_bounty_card(ready)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		card.add_child(row)

		var info := VBoxContainer.new()
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(info)

		var t_lbl := Label.new()
		t_lbl.text = "[%s] %s" % [String(def.get("min_rank", "F")), String(b.get("title", bid))]
		t_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		t_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		TarosUITheme.apply_bold_font(t_lbl, 13, TarosUITheme.COLOR_BRASS_BRIGHT if ready else TarosUITheme.COLOR_PARCHMENT)
		info.add_child(t_lbl)

		var p_lbl := Label.new()
		p_lbl.text = "Progress: %d / %d · Reward: +%d gp, +%d Gold" % [
			prog, target, int(def.get("gp_reward", 50)), int(def.get("gold_reward", 100))
		]
		p_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		p_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		TarosUITheme.apply_bold_font(p_lbl, 11, TarosUITheme.COLOR_EMERALD if ready else TarosUITheme.COLOR_TEXT_SECONDARY)
		info.add_child(p_lbl)

		var claim_btn := Button.new()
		claim_btn.name = "ClaimBtn_%s" % bid
		claim_btn.text = "Claim Reward" if ready else "In Progress"
		claim_btn.disabled = not ready
		claim_btn.custom_minimum_size = Vector2(110, 34)
		claim_btn.pressed.connect(func():
			claim_bounty_by_id(bid)
		)
		row.add_child(claim_btn)
		_claim_buttons[bid] = claim_btn
		_active_list.add_child(card)


func _rebuild_available_list() -> void:
	for c in _available_list.get_children():
		c.queue_free()
	_accept_buttons.clear()

	var avail: Array[Dictionary] = guild_system.get_available_bounties(true)
	_available_header_lbl.text = "Available Town-to-Wilderness Bounties (%d)" % avail.size()
	if avail.is_empty():
		var empty_lbl := Label.new()
		empty_lbl.text = "All available contracts are currently active or completed!"
		empty_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		TarosUITheme.apply_bold_font(empty_lbl, 12, TarosUITheme.COLOR_TEXT_SECONDARY)
		_available_list.add_child(empty_lbl)
		return

	for b in avail:
		var bid: String = String(b.get("id", ""))
		var locked: bool = bool(b.get("locked", false))
		var min_rank: String = String(b.get("min_rank", "F"))
		var category: String = String(b.get("category", "bounty")).capitalize()

		var card := _make_bounty_card(not locked)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		card.add_child(row)

		var info := VBoxContainer.new()
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(info)

		var t_lbl := Label.new()
		t_lbl.text = "[Rank %s · %s] %s" % [min_rank, category, String(b.get("title", bid))]
		t_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		t_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		TarosUITheme.apply_bold_font(t_lbl, 13, TarosUITheme.COLOR_TEXT_DISABLED if locked else TarosUITheme.COLOR_PARCHMENT)
		info.add_child(t_lbl)

		var desc_lbl := Label.new()
		desc_lbl.text = String(b.get("summary", b.get("description", "")))
		desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		desc_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		TarosUITheme.apply_bold_font(desc_lbl, 11, TarosUITheme.COLOR_TEXT_SECONDARY)
		info.add_child(desc_lbl)

		var rew_lbl := Label.new()
		rew_lbl.text = "Reward: +%d gp · +%d Gold · Target: %d" % [
			int(b.get("gp_reward", 50)),
			int(b.get("gold_reward", 100)),
			int(b.get("target", 1))
		]
		rew_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		rew_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		TarosUITheme.apply_bold_font(rew_lbl, 11, TarosUITheme.COLOR_CYAN if not locked else TarosUITheme.COLOR_TEXT_DISABLED)
		info.add_child(rew_lbl)

		var accept_btn := Button.new()
		accept_btn.name = "AcceptBtn_%s" % bid
		accept_btn.text = "Locked (%s)" % min_rank if locked else "Accept"
		accept_btn.disabled = locked
		accept_btn.custom_minimum_size = Vector2(96, 34)
		accept_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		accept_btn.pressed.connect(func():
			accept_bounty_by_id(bid)
		)
		row.add_child(accept_btn)
		_accept_buttons[bid] = accept_btn
		_available_list.add_child(card)


func _make_bounty_card(highlighted: bool) -> PanelContainer:
	var card := PanelContainer.new()
	var csb := StyleBoxFlat.new()
	csb.bg_color = Color(0.15, 0.17, 0.23, 0.94) if highlighted else Color(0.11, 0.11, 0.15, 0.85)
	csb.border_color = TarosUITheme.COLOR_BRASS if highlighted else Color(0.32, 0.30, 0.34, 0.6)
	csb.set_border_width_all(1)
	csb.set_corner_radius_all(5)
	csb.set_content_margin_all(8)
	card.add_theme_stylebox_override("panel", csb)
	return card
