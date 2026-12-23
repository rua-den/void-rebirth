extends RefCounted
const Widgets = preload("res://game/presentation/ui/shared/ui_widgets.gd")
const GearIcon = preload("res://game/presentation/ui/inventory/gear_icon.gd")
const ItemNames = preload("res://game/presentation/ui/shared/item_names.gd")

const SLOT_TITLES: Dictionary = {"weapon": "WEAPON", "armor": "ARMOR", "trinket": "TRINKET"}
const LOADOUT_LOCK_MESSAGE := "Gear is locked during a run. Use Return to Menu, then open Pack."
const LIVE_WEAPON_ONLY := "Only Weapon can be swapped in battle. Other gear changes are in the menu."
const LIVE_SWAP_QUEUED := "Swap queued. The current action finishes first."

## Legacy (stock, non-typed) Pack and equipment side panel. The typed W2 Pack is the
## PackPopup modal; this builder never receives typed models in production.
## Inventory controls consume committed data. All commands and confirmation ownership stay outside.
static func build(model: Dictionary, profile_ready: bool, confirm_action: int, widgets: Widgets,
		actions: Dictionary, _new_pack_item: String = "") -> Dictionary:
	var request_unequip: Callable = actions["unequip"]
	var equip: Callable = actions["equip"]
	var discard: Callable = actions["discard"]
	var failed: bool = String(model.get("app_state", "")) == "FAILED"
	var can_act: bool = profile_ready and not failed and bool(model.get("equipment_editable", true))
	var panel := widgets._panel()
	panel.name = "PackAndEquipment"
	panel.custom_minimum_size.x = 500
	panel.add_theme_constant_override("separation", 10)
	if String(model.get("app_state", "MENU")) != "MENU":
		panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var inventory: Array = model.get("inventory", [])
	var pack_limit := Widgets.pack_capacity(model)
	var full: bool = inventory.size() >= pack_limit

	var header := HBoxContainer.new()
	header.name = "InventoryHeader"
	var title := widgets.styled_label("PACK & EQUIPMENT", &"EyebrowLabel")
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)
	var capacity := widgets.chip("%d / %d" % [inventory.size(), pack_limit], &"ChipDanger" if full else &"ChipGold")
	capacity.name = "CapacityChip"
	header.add_child(capacity)
	panel.add_child(header)

	var stats: Dictionary = model.get("stats", {})
	var stat_row := HBoxContainer.new()
	stat_row.name = "StatRow"
	stat_row.add_theme_constant_override("separation", 8)
	for pair: Array in [["HP", "max_hp"], ["ATK", "attack"], ["DEF", "defense"]]:
		var chip := widgets.chip("%s  %d" % [pair[0], int(stats.get(pair[1], 0))])
		chip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		(chip.get_child(0) as Label).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		stat_row.add_child(chip)
	panel.add_child(stat_row)

	var notice_text: String = String(model.get("last_message", ""))
	var lost_drop: bool = notice_text.to_lower().contains("inventory full")
	if lost_drop:
		panel.add_child(notice(widgets, "Pack full. The last drop was lost; discard something to make room.", true))
	elif full:
		panel.add_child(notice(widgets, "Pack full. New drops will be lost until you discard or equip something.", true))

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

	var detail: Dictionary = _detail_panel(widgets)
	var show_detail: Callable = detail["show"]
	var equipment: Dictionary = model.get("equipment", {})
	var looks: Dictionary[StringName, GearDisplay.Entry] = GearDisplay.from_equipment(equipment)
	var first_detail: GearDisplay.Entry = null
	for slot: String in ["weapon", "armor", "trinket"]:
		var equipped: Dictionary = equipment.get(slot, {})
		var look: GearDisplay.Entry = looks[StringName(slot)]
		var slot_card := card(look, not equipped.is_empty(), slot, true)
		slot_card.name = "Slot_%s" % slot
		var side: HBoxContainer = slot_card.get_meta("side")
		if not equipped.is_empty():
			var unequip := widgets._button("UNEQUIP", func(): request_unequip.call(StringName(slot)))
			unequip.name = "Unequip_%s" % slot
			compact(unequip)
			Widgets.set_disabled(unequip, not can_act)
			_bind_detail(unequip, show_detail, look)
			side.add_child(unequip)
		panel.add_child(slot_card)
		if first_detail == null and not equipped.is_empty():
			first_detail = look

	panel.add_child(detail["box"])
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
		var empty := notice(widgets, "The pack is empty. Gear dropped by enemies lands here.", false)
		empty.name = "EmptyPack"
		inventory_rows.add_child(empty)
	for entry: Dictionary in inventory:
		var template_id: StringName = StringName(String(entry.get("template_id", "item")))
		var look: GearDisplay.Entry = GearDisplay.describe(template_id)
		if not look.known:
			look.display_name = ItemNames.of(String(template_id))
			look.description = ""
		var item_id: String = String(entry.get("item_instance_id", ""))
		var row := card(look, false, String(look.slot), false)
		row.name = "Item_%s" % item_id
		var side: HBoxContainer = row.get_meta("side")
		var equip_button := widgets._button("EQUIP", func(): equip.call(item_id), true)
		equip_button.name = "Equip_%s" % item_id
		compact(equip_button)
		_bind_detail(equip_button, show_detail, look)
		Widgets.set_disabled(equip_button, not can_act)
		side.add_child(equip_button)
		var discard_button := widgets._button("DISCARD", func(): discard.call(item_id))
		discard_button.name = "Discard_%s" % item_id
		compact(discard_button)
		_bind_detail(discard_button, show_detail, look)
		Widgets.set_disabled(discard_button, not can_act)
		side.add_child(discard_button)
		inventory_rows.add_child(row)
		if inventory.find(entry) == 0:
			first_detail = look
	show_detail.call(first_detail)
	return {"panel": panel, "scroll": inventory_scroll, "loadout_feedback": null, "inspect": Callable()}


## One gear card: icon, slot and tier caption, tier-coloured name, description. Buttons go in meta "side".
static func card(look: GearDisplay.Entry, equipped: bool, slot: String, is_slot: bool = false,
		instance_id: String = "", typed: bool = false) -> PanelContainer:
	var tier_color: Color = GearIcon.tier_color(look.tier)
	var plate := PanelContainer.new()
	# The new icon size does not shrink the row or its separate action hit targets.
	if typed:
		plate.custom_minimum_size.y = 72.0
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
	plate.add_theme_stylebox_override("panel", box)
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 12)
	plate.add_child(line)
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
	plate.set_meta("text", text)
	plate.set_meta("side", side)
	return plate


static func _tier_caption(look: GearDisplay.Entry, equipped: bool, is_slot: bool) -> String:
	if look.tier == 0 and not equipped:
		return "EMPTY" if is_slot else "UNRECOGNISED"
	return GearIcon.tier_name(look.tier).to_upper()


static func compact(button: Button) -> void:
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


static func _bind_detail(control: Control, show_detail: Callable, look: GearDisplay.Entry) -> void:
	if not show_detail.is_valid():
		return
	control.focus_entered.connect(func(): show_detail.call(look))
	control.mouse_entered.connect(func(): show_detail.call(look))


static func notice(widgets: Widgets, message: String, warn: bool) -> PanelContainer:
	var box := PanelContainer.new()
	box.theme_type_variation = &"ChipDanger" if warn else &"Chip"
	var label := widgets.styled_label(message, &"MutedLabel")
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size.x = 60
	if warn:
		label.add_theme_color_override("font_color", VoidTokens.DANGER)
	box.add_child(label)
	return box
