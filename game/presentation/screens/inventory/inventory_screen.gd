extends RefCounted
const Widgets = preload("res://game/presentation/ui/shared/ui_widgets.gd")

## Inventory controls consume committed data. All commands and confirmation ownership stay outside.
static func build(model: Dictionary, profile_ready: bool, confirm_action: int, widgets: Widgets, actions: Dictionary) -> Dictionary:
	var request_unequip: Callable = actions["unequip"]
	var equip: Callable = actions["equip"]
	var discard: Callable = actions["discard"]
	var panel := widgets._panel()
	panel.name = "PackAndEquipment"
	panel.custom_minimum_size.x = 460
	if String(model.get("app_state", "MENU")) != "MENU":
		panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	panel.add_child(widgets._label("PACK & EQUIPMENT", 16, Widgets._ACCENT))
	var stats: Dictionary = model.get("stats", {})
	panel.add_child(widgets._label("HP %d    ATK %d    DEF %d" % [stats.get("max_hp", 0), stats.get("attack", 0), stats.get("defense", 0)], 12, Widgets._INK))
	var equipment: Dictionary = model.get("equipment", {})
	for slot: String in ["weapon", "armor", "trinket"]:
		var equipped: Dictionary = equipment.get(slot, {})
		var line := HBoxContainer.new()
		panel.add_child(line)
		var equipped_name: String = Widgets.humanize(String(equipped.get("template_id", ""))) if not equipped.is_empty() else "Empty"
		var slot_label := widgets._label("%s   %s" % [slot.to_upper(), equipped_name], 13, Widgets._INK if not equipped.is_empty() else Widgets._MUTED)
		slot_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		line.add_child(slot_label)
		if not equipped.is_empty():
			var unequip := widgets._button("UNEQUIP", func(): request_unequip.call(StringName(slot)))
			unequip.name = "Unequip_%s" % slot
			unequip.disabled = not profile_ready or String(model.get("app_state", "")) == "FAILED"
			line.add_child(unequip)
	var inventory: Array = model.get("inventory", [])
	var inventory_scroll := ScrollContainer.new()
	inventory_scroll.name = "InventoryScroll"
	inventory_scroll.custom_minimum_size = Vector2(0, 440)
	inventory_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	panel.add_child(inventory_scroll)
	var inventory_rows := VBoxContainer.new()
	inventory_rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	inventory_scroll.add_child(inventory_rows)
	for entry: Dictionary in inventory:
		var row := HBoxContainer.new()
		inventory_rows.add_child(row)
		var item_label := widgets._label(Widgets.humanize(String(entry.get("template_id", "item"))), 13, Widgets._INK)
		item_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(item_label)
		var item_id: String = String(entry.get("item_instance_id", ""))
		var equip_button := widgets._button("EQUIP", func(): equip.call(item_id))
		equip_button.name = "Equip_%s" % item_id
		equip_button.disabled = not profile_ready or String(model.get("app_state", "")) == "FAILED"
		row.add_child(equip_button)
		var discard_button := widgets._button("DISCARD", func(): discard.call(item_id))
		discard_button.name = "Discard_%s" % item_id
		discard_button.disabled = not profile_ready or String(model.get("app_state", "")) == "FAILED"
		row.add_child(discard_button)
	if confirm_action >= 0:
		var confirm := widgets._button("CONFIRM DISCARD", actions["confirm_discard"])
		confirm.name = "ConfirmDiscard"
		panel.add_child(confirm)
		var cancel := widgets._button("CANCEL", actions["cancel_discard"])
		cancel.name = "CancelDiscard"
		panel.add_child(cancel)
	return {"panel": panel, "scroll": inventory_scroll}
