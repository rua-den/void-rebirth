extends RefCounted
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
	if not cell.is_empty() and popup.find_child(cell, true, false) != null:
		return [cell, name]
	return [name]
