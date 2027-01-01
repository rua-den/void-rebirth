extends RefCounted

const PackPopup := preload("res://game/presentation/screens/inventory/pack_popup.gd")
## Test-only translation of "press this Pack control" into the gestures the typed Pack popup
## needs. The popup is a modal: an item's actions exist for the selected cell only, and the
## chest opener sits under the scrim while it is open (the popup's Close button closes it).
## Existing scenario tests keep their intent and call `click_plan` instead of naming cells.


## Names to press, in order, to press `name`. Only the last entry is the requested control.
static func click_plan(root: Node, name: String) -> Array[String]:
	var popup := root.find_child("PackPopup", true, false) as Control
	if popup == null or not popup.is_visible_in_tree():
		return [name]
	if name == "MenuInventory" or name == "CombatInventory":
		return ["PackClose"]
	var target := root.find_child(name, true, false)
	if target != null and not popup.is_ancestor_of(target):
		return ["PackClose", name]  # A control behind the scrim: a player closes the modal first.
	var cell := ""
	if name.begins_with("Equip_") or name.begins_with("Deposit_"):
		cell = "Item_" + name.substr(name.find("_") + 1)
	elif name.begins_with("Withdraw_"):
		cell = "StashItem_" + name.trim_prefix("Withdraw_")
	elif name.begins_with("Unequip_"):
		cell = "Slot_" + name.trim_prefix("Unequip_")
	if not cell.is_empty():
		var source := popup.find_child(cell, true, false) as Control
		if source != null:
			# The action can survive a rebuild (e.g. an atomic swap rolls back).
			# A real player clicks that exact visible enabled action directly;
			# clicking its already-pinned cell again intentionally closes it.
			var pinned_id: String = PackPopup.focus_anchor(popup).get("pinned_id", "")
			var source_id := String(source.get_meta("item_id", ""))
			var action := target as BaseButton
			if (not source_id.is_empty() and source_id == pinned_id
					and action != null and popup.is_ancestor_of(action)
					and action.is_visible_in_tree() and not action.disabled):
				return [name]
			return [cell, name]
	return [name]
