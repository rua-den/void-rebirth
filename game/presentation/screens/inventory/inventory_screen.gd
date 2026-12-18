extends RefCounted
const Widgets = preload("res://game/presentation/ui/shared/ui_widgets.gd")
const GearIcon = preload("res://game/presentation/ui/inventory/gear_icon.gd")

const SLOT_TITLES: Dictionary = {"weapon": "WEAPON", "armor": "ARMOR", "trinket": "TRINKET"}
const LOADOUT_LOCK_MESSAGE := "Gear is locked during a run. Use Return to Menu, then open Pack."
const LIVE_WEAPON_ONLY := "Only Weapon can be swapped in battle. Other gear changes are in the menu."
const LIVE_SWAP_QUEUED := "Swap queued. The current action finishes first."

## Inventory controls consume committed data. All commands and confirmation ownership stay outside.
static func build(model: Dictionary, profile_ready: bool, confirm_action: int, widgets: Widgets,
		actions: Dictionary, new_pack_item: String = "") -> Dictionary:
	var request_unequip: Callable = actions["unequip"]
	var equip: Callable = actions["equip"]
	var discard: Callable = actions["discard"]
	var failed: bool = String(model.get("app_state", "")) == "FAILED"
	var typed: bool = bool(model.get("v101", false))
	var can_act: bool = profile_ready and not failed and bool(model.get("equipment_editable", true))
	var stash_action: Callable = actions.get("transfer_stash", Callable())
	var show_stash: bool = typed and String(model.get("app_state", "")) == "MENU" and stash_action.is_valid()
	var live: bool = profile_ready and typed and not failed and bool(model.get("live_weapon_enabled", false))
	var queued_id: String = String(model.get("live_weapon_pending_item", "")) if live else ""
	var capture_live_swap: Callable = actions.get("capture_live_weapon_swap", Callable())
	var inspect: Callable = actions.get("inspect_item", Callable())
	var panel := widgets._panel()
	panel.name = "PackAndEquipment"
	panel.custom_minimum_size.x = 500
	panel.add_theme_constant_override("separation", 10)
	if String(model.get("app_state", "MENU")) != "MENU":
		panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var inventory: Array = model.get("inventory", [])
	var pack_limit := Widgets.pack_capacity(model)
	var full: bool = inventory.size() >= pack_limit
	var stash: Array = model.get("stash", []) if show_stash else []
	var stash_full: bool = stash.size() >= V101ProfileItems.SHARED_STASH_CAPACITY
	var warn_stash_at_header: bool = (show_stash and stash_full and not full
		and model.get("w2_reward_mode") == "approved_trial")

	var header := HBoxContainer.new()
	header.name = "InventoryHeader"
	var title := widgets.styled_label("PACK & EQUIPMENT", &"EyebrowLabel")
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)
	var capacity := widgets.chip("%d / %d" % [inventory.size(), pack_limit], &"ChipDanger" if full else &"ChipGold")
	capacity.name = "CapacityChip"
	header.add_child(capacity)
	panel.add_child(header)
	if warn_stash_at_header:
		var stash_hint := _notice(widgets, "Shared Stash is full. Take an item to make space.", true)
		stash_hint.name = "SharedStashFullHint"
		panel.add_child(stash_hint)

	var stats: Dictionary = model.get("stats", {})
	var stat_row := HBoxContainer.new()
	stat_row.name = "StatRow"
	if model.get("w2_playtest") == true:
		widgets.build_stat_chips(stat_row, stats, true, String(model.get("app_state", "MENU")) != "MENU")
	else:
		stat_row.add_theme_constant_override("separation", 8)
		var pairs: Array = [["HP", "max_hp"], ["P ATK", "physical_atk"], ["M ATK", "magic_atk"],
			["P DEF", "physical_def"], ["M DEF", "magic_def"]] if typed else [
				["HP", "max_hp"], ["ATK", "attack"], ["DEF", "defense"]]
		for pair: Array in pairs:
			var chip := widgets.chip("%s  %d" % [pair[0], int(stats.get(pair[1], 0))])
			chip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			(chip.get_child(0) as Label).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			stat_row.add_child(chip)
	panel.add_child(stat_row)

	var notice: String = String(model.get("last_message", ""))
	var lost_drop: bool = notice.to_lower().contains("inventory full")
	if typed and (lost_drop or full):
		var intro: String = "Pack full. The last drop was lost." if lost_drop else "Pack full. New drops can be lost."
		var how := (" Return to Menu to store an item in Shared Stash. Weapon SWAP still works in place." if live
			else " Store an item in Shared Stash to make space." if show_stash and not stash_full
			else " Shared Stash is also full." if show_stash else "")
		var hint := _notice(widgets, intro + how, true)
		hint.name = "TypedPackCapacityHint"
		panel.add_child(hint)
	elif lost_drop:
		panel.add_child(_notice(widgets, "Pack full. The last drop was lost; discard something to make room.", true))
	elif full:
		panel.add_child(_notice(widgets, "Pack full. New drops will be lost until you discard or equip something.", true))
	var loadout_feedback: Label
	var lock_hint: String = LOADOUT_LOCK_MESSAGE if String(model.get("app_state", "")) != "MENU" else "Select an available Base character to change gear."
	if typed:
		if live:
			lock_hint = LIVE_WEAPON_ONLY
		var guide_text := "Use SWAP to replace equipped gear. The old item goes back to Pack." if can_act else lock_hint
		if not queued_id.is_empty():
			guide_text = LIVE_SWAP_QUEUED
		var guide := _notice(widgets, guide_text, not can_act and not live)
		guide.get_child(0).name = "PackLoadoutGuide"
		panel.add_child(guide)
		loadout_feedback = widgets.styled_label("", &"BodyLabel")
		loadout_feedback.name = "PackLoadoutFeedback"
		loadout_feedback.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		loadout_feedback.hide()
		panel.add_child(loadout_feedback)

	if confirm_action >= 0:
		var confirm_box := PanelContainer.new()
		confirm_box.theme_type_variation = &"ChipDanger"
		confirm_box.name = "DiscardConfirmation"
		var confirm_col := VBoxContainer.new()
		confirm_col.add_theme_constant_override("separation", 8)
		confirm_box.add_child(confirm_col)
		var ask := widgets.styled_label("Discard this item permanently?", &"BodyLabel")
		ask.add_theme_color_override("font_color", VoidTokens.DANGER)
		confirm_col.add_child(ask)
		var buttons := HBoxContainer.new()
		buttons.add_theme_constant_override("separation", 8)
		var confirm := widgets._button("CONFIRM DISCARD", actions["confirm_discard"], true)
		confirm.name = "ConfirmDiscard"
		confirm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		buttons.add_child(confirm)
		var cancel := widgets._button("CANCEL", actions["cancel_discard"])
		cancel.name = "CancelDiscard"
		cancel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		buttons.add_child(cancel)
		confirm_col.add_child(buttons)
		panel.add_child(confirm_box)

	var request_salvage: Callable = actions.get("request_pack_salvage", Callable()) if can_act else Callable()
	var salvage_prompt: Dictionary = model.get("salvage_confirmation", {}) if request_salvage.is_valid() else {}
	var detail: Dictionary = _comparison_panel(widgets, request_salvage) if typed else _detail_panel(widgets)
	var show_detail: Callable = detail["show"] if not typed else Callable()
	var equipment: Dictionary = model.get("equipment", {})
	var looks: Dictionary[StringName, GearDisplay.Entry] = GearDisplay.from_equipment(equipment)
	var first_detail: GearDisplay.Entry = null
	var slot_names: Array = model.get("equipment_slots", []) if typed else ["weapon", "armor", "trinket"]
	var slot_container: VBoxContainer = panel
	if typed:
		var slot_scroll := ScrollContainer.new()
		slot_scroll.name = "EquipmentSlotsScroll"
		slot_scroll.custom_minimum_size.y = 260.0
		slot_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		slot_scroll.follow_focus = true
		panel.add_child(slot_scroll)
		slot_container = VBoxContainer.new()
		slot_container.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		slot_scroll.add_child(slot_container)
	for slot_key: Variant in slot_names:
		var slot := String(slot_key)
		var equipped: Dictionary = equipment.get(slot, {})
		var look: GearDisplay.Entry = _typed_look(equipped, slot) if typed else looks[StringName(slot)]
		var copy_id := String(equipped.get("item_instance_id", "")) if typed else ""
		var card := _card(look, not equipped.is_empty(), slot, true, copy_id, typed)
		card.name = "Slot_%s" % slot
		var column: VBoxContainer = card.get_meta("text")
		var side: HBoxContainer = card.get_meta("side")
		if not equipped.is_empty():
			var unequip := widgets._button("UNEQUIP", func(): request_unequip.call(StringName(slot)))
			unequip.name = "Unequip_%s" % slot
			_compact(unequip)
			Widgets.set_disabled(unequip, not can_act)
			if typed and not can_act:
				unequip.tooltip_text = lock_hint
			_bind_detail(unequip, show_detail, look)
			if inspect.is_valid():
				side.add_child(_inspect_button(widgets, inspect, String(equipped["item_instance_id"])))
			side.add_child(unequip)
		slot_container.add_child(card)
		if first_detail == null and not equipped.is_empty():
			first_detail = look

	panel.add_child(detail["box"])
	if not salvage_prompt.is_empty():
		(detail["box"] as Control).hide()
		panel.add_child(_salvage_confirmation_panel(widgets, actions, salvage_prompt))
	panel.add_child(widgets.styled_label("PACK", &"MutedLabel"))
	var inventory_scroll := ScrollContainer.new()
	inventory_scroll.name = "InventoryScroll"
	inventory_scroll.custom_minimum_size = Vector2(0, 150)
	inventory_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	inventory_scroll.follow_focus = true
	inventory_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	panel.add_child(inventory_scroll)
	var inventory_rows := VBoxContainer.new()
	inventory_rows.name = "InventoryRows"
	inventory_rows.add_theme_constant_override("separation", 8)
	inventory_rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	inventory_scroll.add_child(inventory_rows)
	if inventory.is_empty():
		var empty := _notice(widgets, "The pack is empty. Gear dropped by enemies lands here.", false)
		empty.name = "EmptyPack"
		inventory_rows.add_child(empty)
	for entry: Dictionary in inventory:
		var template_id: StringName = StringName(String(entry.get("template_id", "item")))
		var look: GearDisplay.Entry = _typed_look(entry, String(entry.get("slot_id", ""))) if typed else GearDisplay.describe(template_id)
		if not typed and not look.known:
			look.display_name = Widgets.humanize(String(template_id))
			look.description = ""
		var item_id: String = String(entry.get("item_instance_id", ""))
		var row := _card(look, false, String(look.slot), false, item_id if typed else "", typed)
		row.name = "Item_%s" % item_id
		if typed and not item_id.is_empty() and item_id == new_pack_item:
			var badge := widgets.chip("NEW", &"ChipGold")
			badge.name = "NewLoot_%s" % item_id
			(row.get_meta("text") as VBoxContainer).add_child(badge)
		var side: HBoxContainer = row.get_meta("side")
		if inspect.is_valid():
			side.add_child(_inspect_button(widgets, inspect, item_id))
		var replaces := typed and equipment.has(String(look.slot))
		var is_live_weapon := live and replaces and String(look.slot) == "weapon"
		var live_action := Callable()
		if is_live_weapon and queued_id.is_empty() and capture_live_swap.is_valid():
			live_action = capture_live_swap.call(item_id)
		var act := live_action if live_action.is_valid() else func(): equip.call(item_id)
		var queued := is_live_weapon and queued_id == item_id
		var caption := "QUEUED" if queued else ("SWAP" if replaces else "EQUIP")
		var equip_button := widgets._button(caption, act, true)
		equip_button.name = "Equip_%s" % item_id
		if typed:
			var available := can_act or live_action.is_valid()
			var tip := "Replace equipped gear and return it to Pack." if replaces else "Equip in the empty slot."
			if is_live_weapon:
				tip = LIVE_SWAP_QUEUED if not queued_id.is_empty() else "Swap after the current action."
			equip_button.tooltip_text = tip if available or (is_live_weapon and not queued_id.is_empty()) else lock_hint
		_compact(equip_button)
		_bind_detail(equip_button, show_detail, look)
		Widgets.set_disabled(equip_button, not can_act and not live_action.is_valid())
		side.add_child(equip_button)
		if show_stash:
			var deposit := _stash_button(widgets, stash_action, item_id, true, can_act and not stash_full)
			if stash_full:
				deposit.tooltip_text = "Shared Stash is full."
			_bind_detail(deposit, show_detail, look)
			side.add_child(deposit)
		if not typed:
			var discard_button := widgets._button("DISCARD", func(): discard.call(item_id))
			discard_button.name = "Discard_%s" % item_id
			_compact(discard_button)
			_bind_detail(discard_button, show_detail, look)
			Widgets.set_disabled(discard_button, not can_act)
			side.add_child(discard_button)
		inventory_rows.add_child(row)
		if inventory.find(entry) == 0:
			first_detail = look
	if show_stash:
		_build_stash(panel, stash, stash_action, can_act, full, stash_full and not warn_stash_at_header, widgets, inspect)
	if show_detail.is_valid():
		show_detail.call(first_detail)
	return {"panel": panel, "scroll": inventory_scroll, "loadout_feedback": loadout_feedback,
		"inspect": detail["show"] if typed else Callable()}


static func _build_stash(panel: VBoxContainer, stash: Array, action: Callable, can_act: bool,
		pack_full: bool, show_full_notice: bool, widgets: Widgets, inspect: Callable) -> void:
	var heading := widgets.styled_label("SHARED STASH  %d / %d" % [stash.size(), V101ProfileItems.SHARED_STASH_CAPACITY], &"MutedLabel")
	heading.name = "SharedStashHeading"
	panel.add_child(heading)
	if show_full_notice:
		var notice := ("Shared Stash and Pack are full. TAKE needs a free Pack slot." if pack_full
			else "Shared Stash is full. Take an item to make space.")
		var hint := _notice(widgets, notice, true)
		hint.name = "SharedStashFullHint"
		panel.add_child(hint)
	if stash.is_empty():
		panel.add_child(_notice(widgets, "Shared Stash is empty. Store an item from Pack.", false))
		return
	var scroll := ScrollContainer.new()
	scroll.name = "SharedStashScroll"
	scroll.custom_minimum_size.y = 112.0
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	panel.add_child(scroll)
	var rows := VBoxContainer.new()
	rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(rows)
	for entry: Dictionary in stash:
		var look := _typed_look(entry, String(entry.get("slot_id", "")))
		var id := String(entry.get("item_instance_id", ""))
		var row := _card(look, false, String(look.slot), false, id, true)
		row.name = "StashItem_%s" % id
		var withdraw := _stash_button(widgets, action, id, false, can_act and not pack_full)
		if pack_full:
			withdraw.tooltip_text = "Pack is full."
		var side: HBoxContainer = row.get_meta("side")
		if inspect.is_valid():
			side.add_child(_inspect_button(widgets, inspect, id))
		side.add_child(withdraw)
		rows.add_child(row)


static func _stash_button(widgets: Widgets, action: Callable, id: String, deposit: bool,
		enabled: bool) -> Button:
	var button := widgets._button("STORE" if deposit else "TAKE", func(): action.call(id, deposit))
	button.name = ("Deposit_" if deposit else "Withdraw_") + id
	button.tooltip_text = "Move to Shared Stash." if deposit else "Move to Pack."
	_compact(button)
	Widgets.set_disabled(button, not enabled)
	return button


static func _typed_name(id: StringName) -> String:
	var family := GearIcon.reward_trial_family(id)
	return String(family).capitalize() if family != &"" else Widgets.humanize(String(id).trim_prefix("w1_"))


## V2 slot and tier come from the committed projection; family labels use exact template IDs.
static func _typed_look(row: Dictionary, slot: String) -> GearDisplay.Entry:
	var id := StringName(row.get("template_id", ""))
	var look := GearDisplay.describe(id, StringName(slot))
	if not row.is_empty():
		look.display_name = _typed_name(id)
		look.tier = int(row.get("tier", 0))
		look.description = String(row.get("quality_id", "")).capitalize()
		look.known = true
	return look


## One gear card: icon, slot and tier caption, tier-coloured name, description. Buttons go in meta "side".
static func _card(look: GearDisplay.Entry, equipped: bool, slot: String, is_slot: bool = false,
		instance_id: String = "", typed: bool = false) -> PanelContainer:
	var tier_color: Color = GearIcon.tier_color(look.tier)
	var card := PanelContainer.new()
	# The new icon size does not shrink the row or its separate action hit targets.
	if typed:
		card.custom_minimum_size.y = 72.0
	var box := StyleBoxFlat.new()
	box.bg_color = Color("17202b") if not equipped else Color("221d12")
	box.border_color = VoidTokens.GOLD if equipped else VoidTokens.PANEL_EDGE
	box.set_border_width_all(2 if equipped else 1)
	box.border_width_left = 5 if equipped else 1
	box.set_corner_radius_all(VoidTokens.RADIUS_CONTROL)
	box.content_margin_left = 10
	box.content_margin_right = 10
	box.content_margin_top = 8
	box.content_margin_bottom = 8
	card.add_theme_stylebox_override("panel", box)
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 12)
	card.add_child(line)
	var icon: Control = GearIcon.create(look, Widgets.PACK_ICON_EXTENT if typed else 56.0,
		look.tier == 0 and not equipped)
	icon.name = "ItemIcon"
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	line.add_child(icon)
	var text := VBoxContainer.new()
	text.add_theme_constant_override("separation", 2)
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.add_child(text)
	var caption_row := HBoxContainer.new()
	caption_row.add_theme_constant_override("separation", 8)
	text.add_child(caption_row)
	var caption := Label.new()
	caption.text = "%s  ·  %s" % [SLOT_TITLES.get(slot, slot.to_upper()), _tier_caption(look, equipped, is_slot)]
	caption.theme_type_variation = &"MutedLabel"
	caption.add_theme_color_override("font_color", tier_color)
	caption_row.add_child(caption)
	# Stable copy number stays useful even after NEW is gone or the game reopens.
	if instance_id.begins_with("item_") and instance_id.trim_prefix("item_").is_valid_int():
		var copy_label := Label.new()
		copy_label.name = "ItemCopyNumber"
		copy_label.theme_type_variation = &"MutedLabel"
		copy_label.text = "#" + instance_id.trim_prefix("item_")
		caption_row.add_child(copy_label)
	if equipped:
		var tag := PanelContainer.new()
		tag.theme_type_variation = &"ChipGold"
		tag.name = "EquippedMarker"
		tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var tag_label := Label.new()
		tag_label.text = "EQUIPPED"
		tag_label.theme_type_variation = &"ChipLabel"
		tag_label.add_theme_color_override("font_color", VoidTokens.GOLD_BRIGHT)
		tag.add_child(tag_label)
		caption_row.add_child(tag)
	var name_label := Label.new()
	name_label.text = look.display_name
	name_label.theme_type_variation = &"BodyLabel"
	name_label.add_theme_color_override("font_color", VoidTokens.INK if look.tier > 0 else VoidTokens.INK_MUTED)
	name_label.add_theme_font_size_override("font_size", 20)
	name_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	name_label.custom_minimum_size.x = 60
	text.add_child(name_label)
	var side := HBoxContainer.new()
	side.add_theme_constant_override("separation", 6)
	side.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	line.add_child(side)
	card.set_meta("text", text)
	card.set_meta("side", side)
	return card


static func _tier_caption(look: GearDisplay.Entry, equipped: bool, is_slot: bool) -> String:
	if look.tier == 0 and not equipped:
		return "EMPTY" if is_slot else "UNRECOGNISED"
	return GearIcon.tier_name(look.tier).to_upper()


static func _compact(button: Button) -> void:
	button.custom_minimum_size = Vector2(0, 36)
	button.add_theme_font_size_override("font_size", 15)


## Detail strip: a fixed-height panel showing the focused or hovered item, so rows stay compact.
static func _detail_panel(widgets: Widgets) -> Dictionary:
	var box := PanelContainer.new()
	box.name = "ItemDetail"
	box.theme_type_variation = &"Chip"
	box.custom_minimum_size.y = 76
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 2)
	box.add_child(column)
	var heading := Label.new()
	heading.theme_type_variation = &"BodyLabel"
	heading.add_theme_font_size_override("font_size", 20)
	column.add_child(heading)
	var body := widgets.styled_label("", &"MutedLabel")
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.custom_minimum_size.x = 60
	column.add_child(body)
	var show := func(look: GearDisplay.Entry) -> void:
		if look == null:
			heading.text = "No item selected"
			heading.add_theme_color_override("font_color", VoidTokens.INK_MUTED)
			body.text = "Nothing to inspect yet."
			return
		heading.text = "%s  ·  %s" % [look.display_name, GearIcon.tier_name(look.tier)]
		heading.add_theme_color_override("font_color", GearIcon.tier_color(look.tier).lerp(Color.WHITE, 0.25))
		body.text = look.description if look.known else "No description recorded."
	return {"box": box, "show": show}


static func _inspect_button(widgets: Widgets, inspect: Callable, id: String) -> Button:
	var button := widgets._button("VIEW", func(): inspect.call(id))
	button.name = "Inspect_" + id
	button.tooltip_text = "View this exact item's rolls and compare with its equipped slot."
	_compact(button)
	return button


static func _salvage_confirmation_panel(widgets: Widgets, actions: Dictionary, quote: Dictionary) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.name = "PackSalvageConfirmation"
	panel.theme_type_variation = &"ChipDanger"
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 8)
	panel.add_child(column)
	var title := _typed_name(StringName(quote["template_id"]))
	var copy_id := String(quote["item_id"]).trim_prefix("item_")
	var label := widgets.styled_label("Permanently salvage %s #%s (%s)?\nReceive +%d Gold and +%d Cogs." % [
		title, copy_id, String(quote["quality_id"]).capitalize(), quote["gold"], quote["cogs"]], &"BodyLabel")
	label.name = "PackSalvageQuote"
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(label)
	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 8)
	column.add_child(buttons)
	var token: int = quote["action_id"]
	# Keep the irreversible action on the side opposite the right-aligned
	# detail opener. Focus is still assigned explicitly to Cancel.
	var confirm := widgets._button("CONFIRM SALVAGE", func(): actions["confirm_pack_salvage"].call(token))
	confirm.name = "ConfirmPackSalvage"
	confirm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	buttons.add_child(confirm)
	var cancel := widgets._button("CANCEL", func(): actions["cancel_pack_salvage"].call(token))
	cancel.name = "CancelPackSalvage"
	cancel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	buttons.add_child(cancel)
	return panel


static func _comparison_panel(widgets: Widgets, request_salvage: Callable) -> Dictionary:
	var box := PanelContainer.new()
	box.name = "ItemDetail"
	box.theme_type_variation = &"Chip"
	var root := VBoxContainer.new()
	box.add_child(root)
	var prompt := widgets.styled_label("Select VIEW on an item to inspect its rolls.", &"MutedLabel")
	root.add_child(prompt)
	var columns := HBoxContainer.new()
	columns.name = "ItemComparison"
	columns.add_theme_constant_override("separation", 12)
	root.add_child(columns)
	var selected := _roll_column(widgets, columns, "SelectedItemRolls")
	var equipped := _roll_column(widgets, columns, "EquippedItemRolls")
	columns.hide()
	var button: Button
	var state := {"quote": {}}
	if request_salvage.is_valid():
		button = widgets._button("SALVAGE", func():
			var opener: Control = state["opener"]
			request_salvage.call(state["quote"].duplicate(), opener.get_global_rect()))
		state["opener"] = button
		button.name = "OpenPackSalvage"
		button.size_flags_horizontal = Control.SIZE_SHRINK_END
		_compact(button)
		root.add_child(button)
		button.hide()
	var show := func(detail: Dictionary) -> void:
		if button != null:
			state["quote"] = detail.get("salvage_quote", {})
			button.visible = not state["quote"].is_empty()
			var guarded := bool(state["quote"].get("keep_weapon", false))
			button.text = "KEEP LAST WEAPON" if guarded else "SALVAGE"
			button.tooltip_text = "Keep a weapon that a Base character can equip." if guarded else ""
			Widgets.set_disabled(button, guarded)
		prompt.visible = detail.is_empty()
		columns.visible = not detail.is_empty()
		if detail.is_empty():
			return
		var left: Dictionary = detail["selected"]
		var right: Dictionary = detail["equipped"]
		var same: bool = left["item_instance_id"] == right.get("item_instance_id", "")
		selected.text = _roll_text("SELECTED", left)
		equipped.text = "ALREADY EQUIPPED" if same else _roll_text("EQUIPPED", right)
	return {"box": box, "show": show}


static func _roll_column(widgets: Widgets, parent: Control, node_name: String) -> Label:
	var label := widgets.styled_label("", &"MutedLabel")
	label.name = node_name
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size.x = 60
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(label)
	return label


static func _roll_text(caption: String, row: Dictionary) -> String:
	if row.is_empty():
		return caption + "\nEmpty slot"
	var slot := String(row["slot_id"])
	var look := _typed_look(row, slot)
	var id := String(row["item_instance_id"]).trim_prefix("item_")
	var lines := PackedStringArray([caption + " · " + Widgets.humanize(slot),
		"%s #%s · %s" % [look.display_name, id, String(row["quality_id"]).capitalize()]])
	for group: String in ["main_rolls", "affixes"]:
		for roll: Dictionary in row.get(group, []):
			var amount: int = int(roll["value"])
			var stat := StringName(roll["stat_id"])
			var ratio := StringName(roll["kind"]) == StatRegistry.PERCENT_BPS or stat in [
				StatRegistry.ATTACK_SPEED, StatRegistry.CAST_SPEED, StatRegistry.PROJECTILE_SPEED,
				StatRegistry.COOLDOWN_REDUCTION]
			var value := Widgets.progression_points(amount, 100) + "%" if ratio else str(amount)
			if stat == StatRegistry.MOVE_SPEED:
				value += " units/s"
			var name := Widgets.humanize(String(stat))
			var affix := String(roll["affix_id"])
			if not affix.is_empty():
				name = "%s · %s" % [Widgets.humanize(affix), name]
			lines.append("%s: %s%s" % [name, "+" if amount > 0 else "", value])
	return "\n".join(lines)


static func _bind_detail(control: Control, show_detail: Callable, look: GearDisplay.Entry) -> void:
	if not show_detail.is_valid():
		return
	control.focus_entered.connect(func(): show_detail.call(look))
	control.mouse_entered.connect(func(): show_detail.call(look))


static func _notice(widgets: Widgets, message: String, warn: bool) -> PanelContainer:
	var box := PanelContainer.new()
	box.theme_type_variation = &"ChipDanger" if warn else &"Chip"
	var label := widgets.styled_label(message, &"MutedLabel")
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size.x = 60
	if warn:
		label.add_theme_color_override("font_color", VoidTokens.DANGER)
	box.add_child(label)
	return box
