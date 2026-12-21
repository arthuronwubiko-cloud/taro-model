class_name HUDStationPanels
extends RefCounted

## Builds and refreshes Stats, Forge, Cauldron, Merchant, Journal, and Command Console modals.

const UITheme := preload("res://scripts/ui/taros_ui_theme.gd")


static func make_modal_header(hud: HUDController, parent_v: VBoxContainer, title_text: String) -> HBoxContainer:
	var hdr_row := HBoxContainer.new()
	hdr_row.add_theme_constant_override("separation", 8)
	var title_lbl := Label.new()
	title_lbl.text = title_text
	title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UITheme.apply_display_font(title_lbl, 15, UITheme.COLOR_BRASS_BRIGHT)
	hdr_row.add_child(title_lbl)

	var close_btn := Button.new()
	close_btn.text = ""
	close_btn.tooltip_text = "Close [Esc]"
	close_btn.custom_minimum_size = Vector2(float(UITheme.MIN_TARGET_PX), float(UITheme.MIN_TARGET_PX))
	UITheme.apply_button_icon(close_btn, "cross", 16)
	var hc: bool = hud.settings_system != null and hud.settings_system.high_contrast_hud
	UITheme.style_button(close_btn, "danger", hc, float(UITheme.MIN_TARGET_PX))
	close_btn.pressed.connect(hud._close_all_panels)
	hdr_row.add_child(close_btn)
	hud._modal_close_buttons.append(close_btn)
	parent_v.add_child(hdr_row)
	return hdr_row


static func resolve_card_asset_id(category: String, item_name: String, fallback_idx: int) -> String:
	if not item_name.is_empty():
		var by_name: String = Asset3DSpecRegistry.find_asset_id_by_source_name(item_name)
		if not by_name.is_empty():
			return by_name
	return Asset3DSpecRegistry.get_category_asset_id(category, fallback_idx)


static func build_all(hud: HUDController) -> void:
	build_stats_panel(hud)
	build_forge_panel(hud)
	build_cauldron_panel(hud)
	build_merchant_panel(hud)
	build_journal_panel(hud)
	build_command_console(hud)


static func _make_modal_scroll(panel: PanelContainer, half_w: float, half_h: float) -> VBoxContainer:
	panel.visible = false
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.offset_left = -half_w
	panel.offset_right = half_w
	panel.offset_top = -half_h
	panel.offset_bottom = half_h

	var scroll := ScrollContainer.new()
	scroll.set_anchors_preset(Control.PRESET_FULL_RECT)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 6)
	scroll.add_child(v)
	panel.add_child(scroll)
	return v


static func build_stats_panel(hud: HUDController) -> void:
	hud.stats_panel = PanelContainer.new()
	var v: VBoxContainer = _make_modal_scroll(hud.stats_panel, 280.0, 290.0)
	make_modal_header(hud, v, "CHARACTER STATS & GEAR")
	hud.stats_asset_card = hud._create_asset_card(v, "wpn_01", Vector2(180.0, 180.0))
	hud.char_stats_label = Label.new()
	v.add_child(hud.char_stats_label)

	for sname: String in ["Strength", "Stamina", "Charisma", "Luck", "Codesses"]:
		var btn := Button.new()
		btn.text = "+1 %s" % sname
		var cap_name: String = sname
		btn.pressed.connect(func():
			if hud.progression != null and hud.progression.allocate_stat(cap_name, 1):
				hud.push_log("Allocated +1 %s" % cap_name)
				refresh_modal_labels(hud)
			else:
				hud.push_log("Cannot allocate %s (need points or higher level cap)." % cap_name)
		)
		v.add_child(btn)

	_build_stats_gear_and_quick_actions(hud, v)
	hud.add_child(hud.stats_panel)


static func _build_stats_gear_and_quick_actions(hud: HUDController, v: VBoxContainer) -> void:
	v.add_child(HSeparator.new())
	var reroll_race_btn := Button.new()
	reroll_race_btn.text = "Reroll Bloodline Race (%d Race Gems)" % ProgressionSystem.RACE_REROLL_GEM_COST
	reroll_race_btn.pressed.connect(func():
		var res: Dictionary = hud.progression.reroll_race_with_gems()
		hud.push_log(String(res.get("message", "")))
		if bool(res.get("ok", false)):
			var new_race: String = String(res["race"])
			if hud.racial != null:
				hud.racial.set_character_race(new_race)
			if hud.player != null:
				hud.player.update_race_appearance(new_race)
		refresh_modal_labels(hud)
	)
	v.add_child(reroll_race_btn)

	var swap_w := Button.new()
	swap_w.text = "Switch Active Weapon (Slot 2)"
	swap_w.pressed.connect(func():
		hud.combat.cycle_owned_weapon()
		refresh_modal_labels(hud)
	)
	v.add_child(swap_w)

	var swap_h := Button.new()
	swap_h.text = "Switch Active Grappling Hook (Slot 3)"
	swap_h.pressed.connect(func():
		hud.combat.cycle_owned_hook()
		refresh_modal_labels(hud)
	)
	v.add_child(swap_h)

	v.add_child(HSeparator.new())
	var qa_title := Label.new()
	qa_title.text = "QUICK ACTIONS"
	qa_title.add_theme_color_override("font_color", UITheme.COLOR_TEXT_SECONDARY)
	v.add_child(qa_title)
	var qa := HFlowContainer.new()
	qa.add_theme_constant_override("h_separation", 6)
	qa.add_theme_constant_override("v_separation", 6)

	hud.quick_journal_btn = _add_qa_btn(qa, "Journal", func():
		hud._toggle_panel(hud.journal_panel)
		if hud.story_system != null:
			hud.story_system.unlock_achievement("story_reader")
			hud.story_system.notify("journal", 1, hud.progression)
	)
	_add_qa_btn(qa, "Skill Tree", func():
		hud._toggle_panel(hud.skill_tree_panel)
		if hud.skill_tree_panel != null and hud.skill_tree_panel.visible:
			hud._rebuild_skill_tree_ui()
	)
	_add_qa_btn(qa, "Settings", func(): hud._toggle_panel(hud.settings_panel))
	_add_qa_btn(qa, "Torch", func():
		if hud.player != null:
			hud.player.toggle_torch()
	)
	_add_qa_btn(qa, "Ping", func():
		if hud.player != null:
			hud.player.place_ping()
	)
	_add_qa_btn(qa, "Save", func():
		if hud.save_manager != null:
			hud.save_manager.save_game("manual")
	)
	v.add_child(qa)


static func _add_qa_btn(parent: Container, label: String, on_press: Callable) -> Button:
	var btn := Button.new()
	btn.text = label
	btn.pressed.connect(on_press)
	parent.add_child(btn)
	return btn


static func update_forge_preview(hud: HUDController) -> void:
	if hud.forge_preview_label == null or hud.forge_heat_slider == null or hud.forge_timing_slider == null:
		return
	var heat_error: float = absf(hud.forge_heat_slider.value - 0.72)
	var timing_error: float = absf(hud.forge_timing_slider.value - 0.85)
	var score: float = 1.0 - (heat_error * 1.4 + timing_error * 1.1)
	var rarity_idx: int = GameCatalog.LootRarity.COMMON
	if score >= 0.88:
		rarity_idx = GameCatalog.LootRarity.MYTHIC
	elif score >= 0.74:
		rarity_idx = GameCatalog.LootRarity.LEGENDARY
	elif score >= 0.56:
		rarity_idx = GameCatalog.LootRarity.EPIC
	elif score >= 0.38:
		rarity_idx = GameCatalog.LootRarity.RARE
	var pct: int = clampi(int(roundf(score * 100.0)), 0, 100)
	var tier_name: String = String(GameCatalog.RARITY_NAMES[rarity_idx])
	hud.forge_preview_label.text = "Precision: %d%% · Projected Rarity: %s" % [pct, tier_name]
	var col: Color = UITheme.COLOR_BRASS_BRIGHT if rarity_idx >= GameCatalog.LootRarity.LEGENDARY else (UITheme.COLOR_VIOLET if rarity_idx == GameCatalog.LootRarity.EPIC else (UITheme.COLOR_CYAN if rarity_idx == GameCatalog.LootRarity.RARE else UITheme.COLOR_TEXT_SECONDARY))
	hud.forge_preview_label.add_theme_color_override("font_color", col)


static func build_forge_panel(hud: HUDController) -> void:
	hud.forge_panel = PanelContainer.new()
	var v: VBoxContainer = _make_modal_scroll(hud.forge_panel, 260.0, 220.0)
	make_modal_header(hud, v, "BLACKSMITH FORGE")

	hud.forge_weapon_opt = OptionButton.new()
	for w in GameCatalog.WEAPONS:
		var wd: Dictionary = w as Dictionary
		hud.forge_weapon_opt.add_item("%s (%s)" % [wd["name"], wd["type"]])
	hud.forge_weapon_opt.item_selected.connect(func(index: int):
		var w_row: Dictionary = GameCatalog.WEAPONS[clampi(index, 0, GameCatalog.WEAPONS.size() - 1)] as Dictionary
		var wname: String = String(w_row["name"]) if not GameCatalog.WEAPONS.is_empty() else ""
		var asset_id: String = resolve_card_asset_id("weapons", wname, index)
		if hud.forge_asset_card != null and not asset_id.is_empty():
			hud.forge_asset_card.set_asset(asset_id)
	)
	v.add_child(hud.forge_weapon_opt)
	hud.forge_asset_card = hud._create_asset_card(v, "wpn_01", Vector2(180.0, 180.0))

	var hlbl := Label.new()
	hlbl.text = "Forge Heat (Ideal ~72%):"
	v.add_child(hlbl)
	hud.forge_heat_slider = HSlider.new()
	hud.forge_heat_slider.min_value = 0.0
	hud.forge_heat_slider.max_value = 1.0
	hud.forge_heat_slider.step = 0.01
	hud.forge_heat_slider.value = 0.72
	hud.forge_heat_slider.value_changed.connect(func(_val: float): update_forge_preview(hud))
	v.add_child(hud.forge_heat_slider)

	var tlbl := Label.new()
	tlbl.text = "Hammer Timing (Ideal ~85%):"
	v.add_child(tlbl)
	hud.forge_timing_slider = HSlider.new()
	hud.forge_timing_slider.min_value = 0.0
	hud.forge_timing_slider.max_value = 1.0
	hud.forge_timing_slider.step = 0.01
	hud.forge_timing_slider.value = 0.85
	hud.forge_timing_slider.value_changed.connect(func(_val: float): update_forge_preview(hud))
	v.add_child(hud.forge_timing_slider)

	hud.forge_preview_label = Label.new()
	hud.forge_preview_label.add_theme_font_size_override("font_size", 13)
	v.add_child(hud.forge_preview_label)
	update_forge_preview(hud)

	var forge_btn := Button.new()
	forge_btn.text = "Forge Weapon (2 Iron Ingots)"
	forge_btn.pressed.connect(func():
		var forge_bonus: float = 0.20 * (hud.skill_tree.get_racial_potency_mult() if hud.skill_tree != null else 1.0) if (hud.racial != null and hud.racial.buff_remaining > 0.0 and hud.racial.active_race == "IRONFORGE_DWARF") else 0.0
		var res: Dictionary = hud.combat.realistic_forge_weapon(hud.forge_weapon_opt.selected, hud.forge_heat_slider.value, hud.forge_timing_slider.value, forge_bonus)
		hud.push_log(String(res.get("message", "")))
	)
	v.add_child(forge_btn)
	hud.add_child(hud.forge_panel)


static func build_cauldron_panel(hud: HUDController) -> void:
	hud.cauldron_panel = PanelContainer.new()
	var v: VBoxContainer = _make_modal_scroll(hud.cauldron_panel, 270.0, 190.0)
	make_modal_header(hud, v, "RITUAL CAULDRON")

	var desc := Label.new()
	desc.text = "Discover an Unknown Pathway Shrine [E] in the realm, then brew sequence potions here to ascend (Seq 9 -> Seq 0)."
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD
	v.add_child(desc)

	hud.cauldron_asset_card = hud._create_asset_card(v, "itm_11", Vector2(180.0, 180.0))

	var brew_btn := Button.new()
	brew_btn.text = "Brew Next Sequence Potion (1 Astral Essence + 1 Moonlight Herb)"
	brew_btn.pressed.connect(func():
		var res: Dictionary = hud.combat.brew_ritual_cauldron_potion(hud.progression)
		hud.push_log(String(res.get("message", "")))
		if bool(res.get("ok", false)) and hud.story_system != null:
			hud.story_system.unlock_achievement("alchemist_brew")
			hud.story_system.complete_side_mission("sm_potion_brew", hud.progression)
			hud.story_system.notify("brew", 1, hud.progression)
	)
	v.add_child(brew_btn)
	hud.add_child(hud.cauldron_panel)


static func build_merchant_panel(hud: HUDController) -> void:
	hud.merchant_panel = PanelContainer.new()
	var v: VBoxContainer = _make_modal_scroll(hud.merchant_panel, 295.0, 245.0)
	make_modal_header(hud, v, "MERCHANT AMARA'S SHOP")

	hud.merchant_favor_label = Label.new()
	hud.merchant_favor_label.autowrap_mode = TextServer.AUTOWRAP_WORD
	v.add_child(hud.merchant_favor_label)
	v.add_child(HSeparator.new())

	_build_merchant_weapons_and_hooks(hud, v)
	_build_merchant_armor_and_supplies(hud, v)
	hud.add_child(hud.merchant_panel)


static func _build_merchant_weapons_and_hooks(hud: HUDController, v: VBoxContainer) -> void:
	hud.merchant_weapon_opt = OptionButton.new()
	for w in GameCatalog.WEAPONS:
		var wd: Dictionary = w as Dictionary
		hud.merchant_weapon_opt.add_item("%s (%s)" % [wd["name"], wd["type"]])
	hud.merchant_weapon_opt.item_selected.connect(func(index: int):
		var wd: Dictionary = GameCatalog.WEAPONS[clampi(index, 0, GameCatalog.WEAPONS.size() - 1)] as Dictionary
		var wname: String = String(wd["name"]) if not GameCatalog.WEAPONS.is_empty() else ""
		var asset_id: String = resolve_card_asset_id("weapons", wname, index)
		if hud.merchant_weapon_card != null and not asset_id.is_empty():
			hud.merchant_weapon_card.set_asset(asset_id)
	)
	v.add_child(hud.merchant_weapon_opt)
	hud.merchant_weapon_card = hud._create_asset_card(v, "wpn_01", Vector2(180.0, 180.0))

	hud.buy_w_btn = Button.new()
	hud.buy_w_btn.text = "Buy Weapon (50g -> Slot [2])"
	hud.buy_w_btn.pressed.connect(func():
		var price: int = hud.story_system.get_trade_price(50, hud.progression.race_name) if (hud.story_system != null and hud.progression != null) else 50
		var res: Dictionary = hud.combat.buy_weapon_from_merchant(hud.progression, hud.merchant_weapon_opt.selected, price)
		hud.push_log(String(res.get("message", "")))
		if bool(res.get("ok", false)) and hud.story_system != null:
			hud.story_system.unlock_achievement("armed_and_ready")
		refresh_modal_labels(hud)
	)
	v.add_child(hud.buy_w_btn)
	v.add_child(HSeparator.new())

	hud.merchant_hook_opt = OptionButton.new()
	for h_id in GameCatalog.GRAPPLING_HOOK_SPECS.keys():
		var spec: Dictionary = GameCatalog.GRAPPLING_HOOK_SPECS[h_id] as Dictionary
		hud.merchant_hook_opt.add_item("%s (Range %.0fm)" % [spec["name"], spec["range"]], int(h_id))
	hud.merchant_hook_opt.item_selected.connect(func(index: int):
		var h_id: int = hud.merchant_hook_opt.get_item_id(index)
		var hspec: Dictionary = GameCatalog.GRAPPLING_HOOK_SPECS.get(h_id, {}) as Dictionary
		var asset_id: String = resolve_card_asset_id("hooks", String(hspec.get("name", "")), index)
		if hud.merchant_hook_card != null and not asset_id.is_empty():
			hud.merchant_hook_card.set_asset(asset_id)
	)
	v.add_child(hud.merchant_hook_opt)
	hud.merchant_hook_card = hud._create_asset_card(v, "hook_01", Vector2(180.0, 180.0))

	hud.buy_h_btn = Button.new()
	hud.buy_h_btn.text = "Buy Grappling Hook (60g -> Slot [3])"
	hud.buy_h_btn.pressed.connect(func():
		var hook_id: int = hud.merchant_hook_opt.get_selected_id()
		var price: int = hud.story_system.get_trade_price(60, hud.progression.race_name) if (hud.story_system != null and hud.progression != null) else 60
		var res: Dictionary = hud.combat.buy_hook_from_merchant(hud.progression, hook_id, price)
		hud.push_log(String(res.get("message", "")))
		if bool(res.get("ok", false)) and hud.story_system != null:
			hud.story_system.unlock_achievement("hooked_in")
		refresh_modal_labels(hud)
	)
	v.add_child(hud.buy_h_btn)


static func _build_merchant_armor_and_supplies(hud: HUDController, v: VBoxContainer) -> void:
	v.add_child(HSeparator.new())
	var armor_opt := OptionButton.new()
	for arm in GameCatalog.ARMORS:
		var ad: Dictionary = arm as Dictionary
		armor_opt.add_item("%s (%.0f%% DEF, +%d HP — %dg)" % [ad["name"], float(ad["def"]) * 100.0, int(ad["hp_bonus"]), int(ad["price"])])
	armor_opt.item_selected.connect(func(index: int):
		var ad: Dictionary = GameCatalog.ARMORS[clampi(index, 0, GameCatalog.ARMORS.size() - 1)] as Dictionary
		var aname: String = String(ad["name"]) if not GameCatalog.ARMORS.is_empty() else ""
		var asset_id: String = resolve_card_asset_id("armor", aname, index)
		if hud.merchant_armor_card != null and not asset_id.is_empty():
			hud.merchant_armor_card.set_asset(asset_id)
	)
	v.add_child(armor_opt)
	hud.merchant_armor_card = hud._create_asset_card(v, "arm_01", Vector2(180.0, 180.0))

	var buy_arm_btn := Button.new()
	buy_arm_btn.text = "Buy & Equip Selected Armor Set"
	buy_arm_btn.pressed.connect(func():
		var ad: Dictionary = GameCatalog.ARMORS[armor_opt.selected] as Dictionary
		var base_p: int = int(ad["price"])
		var price: int = hud.story_system.get_trade_price(base_p, hud.progression.race_name) if (hud.story_system != null and hud.progression != null) else base_p
		var res: Dictionary = hud.combat.buy_armor_from_merchant(hud.progression, armor_opt.selected, price)
		hud.push_log(String(res.get("message", "")))
		refresh_modal_labels(hud)
	)
	v.add_child(buy_arm_btn)
	v.add_child(HSeparator.new())

	var shop_btn := Button.new()
	shop_btn.text = "Buy Alchemist & Smith Supply Bundle (40g)"
	shop_btn.pressed.connect(func():
		var res: Dictionary = hud.combat.buy_merchant_bundle(hud.progression)
		hud.push_log(String(res.get("message", "")))
		refresh_modal_labels(hud)
	)
	v.add_child(shop_btn)

	hud.buy_banner_btn = Button.new()
	hud.buy_banner_btn.text = "Buy & Raise Neutral Banner (45g)"
	hud.buy_banner_btn.pressed.connect(func():
		if hud.story_system != null and hud.progression != null:
			var res: Dictionary = hud.story_system.buy_neutral_banner(hud.progression)
			hud.push_log(String(res.get("message", "")))
			refresh_modal_labels(hud)
	)
	v.add_child(hud.buy_banner_btn)


static func build_journal_panel(hud: HUDController) -> void:
	hud.journal_panel = PanelContainer.new()
	var v: VBoxContainer = _make_modal_scroll(hud.journal_panel, 440.0, 305.0)
	make_modal_header(hud, v, "STORY JOURNAL, BOUNTIES & ACHIEVEMENTS")

	var tab_bar := HFlowContainer.new()
	tab_bar.name = "JournalTabBar"
	tab_bar.add_theme_constant_override("h_separation", 4)
	tab_bar.add_theme_constant_override("v_separation", 4)
	v.add_child(tab_bar)

	var body_host := VBoxContainer.new()
	body_host.name = "JournalTabBody"
	body_host.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body_host.add_theme_constant_override("separation", 6)
	v.add_child(body_host)

	var summary_box := VBoxContainer.new()
	summary_box.name = "JournalSummaryContainer"
	hud.journal_label = Label.new()
	hud.journal_label.autowrap_mode = TextServer.AUTOWRAP_WORD
	summary_box.add_child(hud.journal_label)
	summary_box.add_child(HSeparator.new())
	var chron_hdr := Label.new()
	chron_hdr.text = "6-VOLUME TAROS CHRONICLE · FORESHADOWING (VOL. VII / VIII / XI) · ACADEMY MEMORIALS"
	chron_hdr.autowrap_mode = TextServer.AUTOWRAP_WORD
	UITheme.apply_display_font(chron_hdr, 12, UITheme.COLOR_BRASS_BRIGHT)
	summary_box.add_child(chron_hdr)
	hud.journal_chronicle_label = Label.new()
	hud.journal_chronicle_label.name = "JournalChronicleLabel"
	hud.journal_chronicle_label.autowrap_mode = TextServer.AUTOWRAP_WORD
	summary_box.add_child(hud.journal_chronicle_label)
	body_host.add_child(summary_box)

	var interactive_box := VBoxContainer.new()
	interactive_box.name = "JournalInteractiveList"
	interactive_box.visible = false
	interactive_box.add_theme_constant_override("separation", 5)
	body_host.add_child(interactive_box)

	hud.set_meta("journal_tab", "active")
	hud.set_meta("ach_filter", "all")
	hud.set_meta("ach_search", "")

	var tab_defs: Array[Array] = [
		["active", "Active"],
		["act1", "Act I"],
		["act2", "Act II"],
		["side", "Side"],
		["bounties", "Bounties"],
		["achievements", "Achievements"],
		["chronicle", "Chronicle"],
	]
	for td: Array in tab_defs:
		var tid: String = String(td[0])
		var tb := Button.new()
		tb.text = String(td[1])
		var cap_id: String = tid
		tb.pressed.connect(func():
			hud.set_meta("journal_tab", cap_id)
			refresh_journal_tab(hud)
		)
		tab_bar.add_child(tb)

	hud.add_child(hud.journal_panel)


static func refresh_journal_tab(hud: HUDController) -> void:
	if hud.journal_panel == null:
		return
	var cur_tab: String = String(hud.get_meta("journal_tab", "active"))
	var summary_box: Control = hud.journal_panel.find_child("JournalSummaryContainer", true, false) as Control
	var list_box: VBoxContainer = hud.journal_panel.find_child("JournalInteractiveList", true, false) as VBoxContainer
	var tab_bar: Control = hud.journal_panel.find_child("JournalTabBar", true, false) as Control
	if tab_bar != null:
		var tab_keys: Array[String] = ["active", "act1", "act2", "side", "bounties", "achievements", "chronicle"]
		var idx := 0
		for ch in tab_bar.get_children():
			if ch is Button and idx < tab_keys.size():
				UITheme.style_pill(ch as Button, UITheme.COLOR_BRASS, UITheme.COLOR_SLATE, true, tab_keys[idx] == cur_tab, 6)
			idx += 1
	if summary_box != null:
		summary_box.visible = (cur_tab == "active" or cur_tab == "chronicle")
	if list_box == null:
		return
	for c in list_box.get_children():
		list_box.remove_child(c)
		c.queue_free()
	list_box.visible = (cur_tab != "chronicle")
	if cur_tab == "chronicle" or hud.story_system == null:
		return
	var st: StoryAndFactionSystem = hud.story_system
	if cur_tab == "active":
		var qsum: Dictionary = st.get_tracked_quest_summary()
		var hdr := Label.new()
		hdr.text = "TRACKED: %s (%d/%d) — %s" % [String(qsum.get("title", "")), int(qsum.get("progress", 0)), int(qsum.get("target", 1)), String(qsum.get("subtitle", ""))]
		hdr.autowrap_mode = TextServer.AUTOWRAP_WORD
		UITheme.apply_bold_font(hdr, 12, UITheme.COLOR_BRASS_BRIGHT)
		list_box.add_child(hdr)
		return
	if cur_tab == "act1" or cur_tab == "act2":
		var pfx: String = "act1_" if cur_tab == "act1" else "act2_"
		for m: Dictionary in st.main_missions:
			var mid: String = String(m.get("id", ""))
			if not mid.begins_with(pfx):
				continue
			var row := HBoxContainer.new()
			var lbl := Label.new()
			lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			lbl.text = "[%s] %s — %s" % ["DONE" if bool(m.get("done", false)) else "OPEN", mid, String(m.get("title", ""))]
			row.add_child(lbl)
			if not bool(m.get("done", false)):
				var tbtn := Button.new()
				tbtn.text = "Tracking" if st.tracked_quest_id == mid else "Track"
				var cap_m: String = mid
				tbtn.pressed.connect(func():
					st.set_tracked_quest(cap_m)
					refresh_journal_tab(hud)
				)
				row.add_child(tbtn)
			list_box.add_child(row)
		return
	if cur_tab == "side":
		for q: Dictionary in st.side_quests:
			var sqid: String = String(q.get("id", ""))
			var row := HBoxContainer.new()
			var lbl := Label.new()
			lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			lbl.autowrap_mode = TextServer.AUTOWRAP_WORD
			lbl.text = "[%d/%d] %s — %s" % [int(q.get("progress", 0)), int(q.get("target", 1)), String(q.get("title", "")), String(q.get("desc", ""))]
			row.add_child(lbl)
			if not bool(q.get("done", false)):
				var tbtn := Button.new()
				tbtn.text = "Tracking" if st.tracked_quest_id == sqid else "Track"
				var cap_q: String = sqid
				tbtn.pressed.connect(func():
					st.set_tracked_quest(cap_q)
					refresh_journal_tab(hud)
				)
				row.add_child(tbtn)
			list_box.add_child(row)
		return
	if cur_tab == "bounties":
		if hud.guild_system == null:
			var na := Label.new()
			na.text = "Guild system unavailable."
			list_box.add_child(na)
			return
		var g_hdr := Label.new()
		g_hdr.text = "Guild Rank %s · %d GP · Active Contracts: %d" % [hud.guild_system.current_rank, hud.guild_system.guild_points, hud.guild_system.get_active_bounties().size()]
		UITheme.apply_bold_font(g_hdr, 12, UITheme.COLOR_BRASS_BRIGHT)
		list_box.add_child(g_hdr)
		for ab: Dictionary in hud.guild_system.get_active_bounties():
			var al := Label.new()
			al.text = "• [ACTIVE %d/%d] %s" % [int(ab.get("progress", 0)), int(ab.get("target", 1)), String(ab.get("title", ""))]
			list_box.add_child(al)
		for av: Dictionary in hud.guild_system.get_available_bounties(true):
			var vl := Label.new()
			vl.text = "• [Rank %s] %s — %s" % [String(av.get("min_rank", "F")), String(av.get("title", "")), String(av.get("summary", ""))]
			vl.autowrap_mode = TextServer.AUTOWRAP_WORD
			list_box.add_child(vl)
		return
	if cur_tab == "achievements":
		var filt: String = String(hud.get_meta("ach_filter", "all"))
		var srch: String = String(hud.get_meta("ach_search", "")).to_lower()
		var total_a: int = st.achievements.size()
		var done_a: int = 0
		for ak in st.achievements.keys():
			if bool((st.achievements[ak] as Dictionary).get("unlocked", false)):
				done_a += 1
		var top_row := HBoxContainer.new()
		var cnt_lbl := Label.new()
		cnt_lbl.text = "ACHIEVEMENTS: %d / %d" % [done_a, total_a]
		UITheme.apply_bold_font(cnt_lbl, 12, UITheme.COLOR_BRASS_BRIGHT)
		top_row.add_child(cnt_lbl)
		var s_edit := LineEdit.new()
		s_edit.placeholder_text = "Search achievements..."
		s_edit.text = String(hud.get_meta("ach_search", ""))
		s_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		s_edit.text_submitted.connect(func(txt: String):
			hud.set_meta("ach_search", txt)
			refresh_journal_tab(hud)
		)
		top_row.add_child(s_edit)
		for fkey: String in ["all", "unlocked", "locked"]:
			var fb := Button.new()
			fb.text = fkey.capitalize()
			var cap_f: String = fkey
			fb.pressed.connect(func():
				hud.set_meta("ach_filter", cap_f)
				refresh_journal_tab(hud)
			)
			UITheme.style_pill(fb, UITheme.COLOR_BRASS, UITheme.COLOR_SLATE, true, fkey == filt, 5)
			top_row.add_child(fb)
		list_box.add_child(top_row)
		for ak_v in st.achievements.keys():
			var aid: String = String(ak_v)
			var ad: Dictionary = st.achievements[ak_v] as Dictionary
			var is_u: bool = bool(ad.get("unlocked", false))
			if filt == "unlocked" and not is_u: continue
			if filt == "locked" and is_u: continue
			var ttl: String = String(ad.get("title", aid))
			var dsc: String = String(ad.get("desc", ""))
			if not srch.is_empty() and not (ttl + " " + dsc + " " + aid).to_lower().contains(srch): continue
			var ap: Dictionary = st.get_achievement_progress(aid)
			var row_a := VBoxContainer.new()
			var al := Label.new()
			al.text = "%s %s — %s" % ["★" if is_u else "○", ttl, dsc]
			al.autowrap_mode = TextServer.AUTOWRAP_WORD
			al.add_theme_color_override("font_color", UITheme.COLOR_BRASS_BRIGHT if is_u else UITheme.COLOR_TEXT_SECONDARY)
			row_a.add_child(al)
			if int(ap.get("target", 1)) > 1:
				var pb := ProgressBar.new()
				pb.min_value = 0
				pb.max_value = int(ap.get("target", 1))
				pb.value = int(ap.get("current", 0))
				pb.custom_minimum_size = Vector2(0, 6)
				row_a.add_child(pb)
			list_box.add_child(row_a)


static func build_command_console(hud: HUDController) -> void:
	hud.command_panel = PanelContainer.new()
	hud.command_panel.visible = false
	hud.command_panel.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	hud.command_panel.offset_left = 18.0
	hud.command_panel.offset_right = -18.0
	hud.command_panel.offset_bottom = -96.0
	hud.command_panel.offset_top = -204.0

	var v := VBoxContainer.new()
	hud.command_output_label = Label.new()
	hud.command_output_label.text = "Command Console [/] — Type /help for commands, Enter to run, Esc to close."
	hud.command_output_label.autowrap_mode = TextServer.AUTOWRAP_WORD
	v.add_child(hud.command_output_label)

	hud.command_input = LineEdit.new()
	hud.command_input.placeholder_text = "/gamemode creative | /pathway random | /summon Ash_Wyvern 80 | /tpbiome tundra | /help"
	hud.command_input.text_submitted.connect(func(txt: String):
		if hud.command_system != null:
			var out: String = hud.command_system.execute_command(txt)
			if not out.is_empty():
				hud.command_output_label.text = out
				hud.push_log(out)
		hud.command_input.text = ""
	)
	v.add_child(hud.command_input)
	hud.command_panel.add_child(v)
	hud.add_child(hud.command_panel)


static func refresh_modal_labels(hud: HUDController) -> void:
	if hud.char_stats_label != null and hud.progression != null and hud.combat != null:
		hud.char_stats_label.text = "Name: %s (%s | %s) | Attire: %s\nLevel %d | Stat Cap: %d / 7000 | Unspent: %d | Race Gems: %d\nSTR: %d | STA: %d | CHA: %d | LCK: %d | COD: %d\nOwned Weapons: %d | Owned Hooks: %d" % [
			hud.progression.character_name, hud.progression.culture, hud.progression.race_name, hud.progression.starter_attire,
			hud.progression.level, hud.progression.get_current_stat_cap(), hud.progression.unspent_stat_points, hud.progression.race_gems,
			hud.progression.stats["Strength"], hud.progression.stats["Stamina"],
			hud.progression.stats["Charisma"], hud.progression.stats["Luck"], hud.progression.stats["Codesses"],
			hud.combat.owned_weapons.size(), hud.combat.owned_hooks.size()
		]
		_refresh_stats_asset_card(hud)
	if hud.story_system != null and hud.progression != null:
		if hud.journal_label != null:
			hud.journal_label.text = hud.story_system.get_journal_summary(hud.progression.race_name)
		_refresh_merchant_labels(hud)
	refresh_journal_tab(hud)
	if hud.journal_chronicle_label != null:
		var lc: LoreChronicleSystem = hud.lore_chronicle_system
		if lc == null and hud.story_system != null and hud.story_system.has_method("_ensure_lore_chronicle"):
			lc = hud.story_system._ensure_lore_chronicle()
		hud.journal_chronicle_label.text = format_chronicle_summary(lc)
	hud._refresh_map_info_text()
	hud._rebuild_waygate_buttons()


static func format_chronicle_summary(lc: LoreChronicleSystem) -> String:
	if lc == null:
		return "Taros Chronicle archive awaiting initialization."
	var lines: PackedStringArray = PackedStringArray()
	var vols: Array = lc.get_playable_volumes()
	lines.append("Playable Arc (Volumes I–VI):")
	for v_var in vols:
		if v_var is Dictionary:
			var vd: Dictionary = v_var as Dictionary
			lines.append("  • Vol. %s — %s" % [
				str(vd.get("roman", vd.get("volume", "?"))),
				String(vd.get("title", "Untitled Volume"))
			])

	var clues: Array[Dictionary] = lc.get_discovered_foreshadowing_summary()
	var fchars: Array[Dictionary] = lc.get_foreshadowed_characters()
	lines.append("")
	lines.append("Foreshadowing Threads (Vol. VII / VIII / XI) — %d Clues Discovered (%d Figures Tracked):" % [clues.size(), fchars.size()])
	if clues.is_empty():
		lines.append("  • Speak with Dawnlight townsfolk & Academy scholars to uncover echoes of Volumes VII, VIII, and XI.")
	else:
		for cl in clues:
			lines.append("  • [Vol. %d · %s] %s" % [
				int(cl.get("target_volume", 7)),
				String(cl.get("character_name", "Unknown")),
				String(cl.get("line", ""))
			])

	var memorials: Array[Dictionary] = lc.get_memorial_entries()
	lines.append("")
	lines.append("Academy Memorials (%d Fallen):" % memorials.size())
	if memorials.is_empty():
		lines.append("  • No classmates have fallen yet. Cherish your bonds at the Dawnlight Cloister.")
	else:
		for mem in memorials:
			var ks: String = String(mem.get("keepsake", ""))
			var ks_str: String = (" · Keepsake: %s" % ks) if not ks.is_empty() else ""
			lines.append("  • %s (Vol. %d) — %s%s" % [
				String(mem.get("name", mem.get("char_id", "Fallen Ally"))),
				int(mem.get("volume", 1)),
				String(mem.get("cause", "Fell in the line of duty")),
				ks_str
			])
	return "\n".join(lines)


static func _refresh_stats_asset_card(hud: HUDController) -> void:
	if hud.stats_asset_card == null:
		return
	if hud.combat.active_slot == 2 and hud.combat.has_any_weapon():
		var w_entry: Dictionary = hud.combat.owned_weapons[hud.combat.equipped_owned_weapon_pos] as Dictionary
		var w_idx: int = int(w_entry.get("index", 0))
		var w_row: Dictionary = GameCatalog.WEAPONS[clampi(w_idx, 0, GameCatalog.WEAPONS.size() - 1)] as Dictionary
		var weapon_name: String = String(w_entry.get("name", String(w_row["name"]) if not GameCatalog.WEAPONS.is_empty() else ""))
		hud.stats_asset_card.set_asset(resolve_card_asset_id("weapons", weapon_name, w_idx))
	elif hud.combat.active_slot == 3 and hud.combat.has_any_hook():
		var hook_index: int = int(hud.combat.owned_hooks[hud.combat.equipped_owned_hook_pos])
		var h_spec: Dictionary = GameCatalog.GRAPPLING_HOOK_SPECS.get(hook_index, {}) as Dictionary
		hud.stats_asset_card.set_asset(resolve_card_asset_id("hooks", String(h_spec.get("name", "")), hook_index))
	elif not hud.combat.equipped_armor.is_empty():
		var armor_index: int = 0
		var armor_name: String = String(hud.combat.equipped_armor.get("name", ""))
		for armor_i: int in range(GameCatalog.ARMORS.size()):
			var ad: Dictionary = GameCatalog.ARMORS[armor_i] as Dictionary
			if String(ad["name"]) == armor_name:
				armor_index = armor_i
				break
		hud.stats_asset_card.set_asset(resolve_card_asset_id("armor", armor_name, armor_index))


static func _refresh_merchant_labels(hud: HUDController) -> void:
	if hud.merchant_favor_label == null:
		return
	var fav_lbl: String = hud.story_system.get_favorability_label(hud.progression.race_name)
	var w_price: int = hud.story_system.get_trade_price(50, hud.progression.race_name)
	var h_price: int = hud.story_system.get_trade_price(60, hud.progression.race_name)
	hud.merchant_favor_label.text = "Bloodline: %s | Standing: %s\nGold: %dg | Neutral Banner: %s" % [
		hud.progression.race_name, fav_lbl, hud.progression.gold_pounds,
		"RAISED (1.0x Fair Trade)" if hud.story_system.neutral_banner_active else ("OWNED (Lowered)" if hud.story_system.neutral_banner_owned else "Not Owned")
	]
	if hud.buy_w_btn != null:
		hud.buy_w_btn.text = "Buy Selected Weapon (%dg -> Slot [2])" % w_price
	if hud.buy_h_btn != null:
		hud.buy_h_btn.text = "Buy Selected Grappling Hook (%dg -> Slot [3])" % h_price
	if hud.buy_banner_btn != null:
		if hud.story_system.neutral_banner_owned:
			hud.buy_banner_btn.text = "Lower Neutral Banner" if hud.story_system.neutral_banner_active else "Raise Neutral Banner (1.0x Fair Trade)"
		else:
			hud.buy_banner_btn.text = "Buy & Raise Neutral Banner (45g)"
