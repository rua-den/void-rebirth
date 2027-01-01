extends GutTest
## V10: presentation of the pack and equipment panel. Mockup fixtures only.

const InventoryScreen = preload("res://game/presentation/screens/inventory/inventory_screen.gd")
const Widgets = preload("res://game/presentation/ui/shared/ui_widgets.gd")
const GearIcon = preload("res://game/presentation/ui/inventory/gear_icon.gd")
const Chrome = preload("res://game/presentation/ui/inventory/pack_chrome.gd")
const PackPopup = preload("res://game/presentation/screens/inventory/pack_popup.gd")


func _actions(calls: Array[String]) -> Dictionary:
	return {
		"unequip": func(slot: StringName): calls.append("unequip:" + String(slot)),
		"equip": func(item_id: String): calls.append("equip:" + item_id),
		"discard": func(item_id: String): calls.append("discard:" + item_id),
		"confirm_discard": func(): calls.append("confirm"),
		"cancel_discard": func(): calls.append("cancel"),
	}


func _build(model: Dictionary, ready: bool = true, confirm: int = -1, calls: Array[String] = []) -> Dictionary:
	var built: Dictionary = InventoryScreen.build(model, ready, confirm, Widgets.new(), _actions(calls))
	add_child_autofree(built["panel"])
	return built


func _items(count: int) -> Array:
	var ids: Array[String] = []
	for id: StringName in GearDisplay.known_ids():
		ids.append(String(id))
	var items: Array = []
	for i: int in range(count):
		items.append({"template_id": ids[i % ids.size()], "item_instance_id": "player_warrior#%d" % (i + 1)})
	return items


func _texts(root: Node) -> Array[String]:
	var found: Array[String] = []
	for node: Node in root.find_children("*", "Label", true, false):
		found.append((node as Label).text)
	for node: Node in root.find_children("*", "Button", true, false):
		found.append((node as Button).text)
	return found


func test_no_raw_identifier_is_shown() -> void:
	var model := {"app_state": "RUNNING", "equipment": {"weapon": {"template_id": "iron_falchion"}}, "inventory": _items(9) + [{"template_id": "mystery_relic", "item_instance_id": "x#1"}]}
	var panel: Control = _build(model)["panel"]
	for text: String in _texts(panel):
		assert_false(text.contains("_"), "no raw id in '%s'" % text)
	assert_true(_texts(panel).has("Iron Falchion"))
	assert_true(_texts(panel).has("Mystery Relic"), "unknown template is humanized, not hidden")


func test_equipped_slots_carry_a_marker_and_empty_slots_do_not() -> void:
	var model := {"app_state": "RUNNING", "equipment": {"weapon": {"template_id": "rusted_blade"}}, "inventory": []}
	var panel: Control = _build(model)["panel"]
	assert_eq(panel.find_children("EquippedMarker", "PanelContainer", true, false).size(), 1)
	assert_not_null(panel.find_child("Unequip_weapon", true, false))
	assert_null(panel.find_child("Unequip_armor", true, false))
	assert_true(_texts(panel).has("EMPTY") or _texts(panel).any(func(t: String) -> bool: return t.contains("EMPTY")))


func test_empty_pack_shows_a_placeholder_and_capacity() -> void:
	var panel: Control = _build({"app_state": "MENU", "inventory": []})["panel"]
	assert_not_null(panel.find_child("EmptyPack", true, false))
	assert_eq(((panel.find_child("CapacityChip", true, false) as Control).get_child(0) as Label).text, "0 / 24")


func test_full_pack_warns_and_marks_capacity_as_danger() -> void:
	var panel: Control = _build({"app_state": "MENU", "inventory": _items(24)})["panel"]
	var chip := panel.find_child("CapacityChip", true, false) as Control
	assert_eq(chip.theme_type_variation, &"ChipDanger")
	assert_true(_texts(panel).any(func(t: String) -> bool: return t.begins_with("Pack full")))
	assert_not_null(panel.find_child("Equip_player_warrior#24", true, false))


func test_rejected_loot_message_surfaces_as_a_notice() -> void:
	var panel: Control = _build({"app_state": "RUNNING", "inventory": _items(24), "last_message": "Inventory full; loot lost"})["panel"]
	assert_true(_texts(panel).any(func(t: String) -> bool: return t.contains("last drop was lost")))


func test_commands_are_disabled_and_unfocusable_when_profile_not_ready() -> void:
	var model := {"app_state": "RUNNING", "equipment": {"weapon": {"template_id": "rusted_blade"}}, "inventory": _items(1)}
	var panel: Control = _build(model, false)["panel"]
	for button_name: String in ["Unequip_weapon", "Equip_player_warrior#1", "Discard_player_warrior#1"]:
		var button := panel.find_child(button_name, true, false) as Button
		assert_true(button.disabled, button_name)
		assert_eq(button.focus_mode, Control.FOCUS_NONE, button_name)


func test_confirmation_only_appears_when_a_discard_is_pending() -> void:
	var model := {"app_state": "RUNNING", "inventory": _items(2)}
	assert_null((_build(model)["panel"] as Control).find_child("ConfirmDiscard", true, false))
	var calls: Array[String] = []
	var panel: Control = _build(model, true, 3, calls)["panel"]
	(panel.find_child("ConfirmDiscard", true, false) as Button).pressed.emit()
	(panel.find_child("CancelDiscard", true, false) as Button).pressed.emit()
	assert_eq(calls, ["confirm", "cancel"])


func test_focusing_an_item_updates_the_detail_strip() -> void:
	var model := {"app_state": "RUNNING", "inventory": [
		{"template_id": "rusted_blade", "item_instance_id": "a#1"}, {"template_id": "void_shard", "item_instance_id": "a#2"}]}
	var panel: Control = _build(model)["panel"]
	var detail := panel.find_child("ItemDetail", true, false) as Control
	var heading := detail.get_child(0).get_child(0) as Label
	assert_true(heading.text.begins_with("Rusted Blade"))
	(panel.find_child("Equip_a#2", true, false) as Button).focus_entered.emit()
	assert_true(heading.text.begins_with("Void Shard"))
	assert_string_contains((detail.get_child(0).get_child(1) as Label).text, "void")


func test_scroll_handle_and_panel_name_contract() -> void:
	var built: Dictionary = _build({"app_state": "RUNNING", "inventory": _items(3)})
	assert_eq((built["panel"] as Control).name, &"PackAndEquipment")
	assert_true(built["scroll"] is ScrollContainer)


func test_every_gear_icon_key_draws_without_error() -> void:
	var entries: Array[GearDisplay.Entry] = []
	for id: StringName in GearDisplay.known_ids():
		entries.append(GearDisplay.describe(id))
	for slot: StringName in GearDisplay.SLOTS:
		entries.append(GearDisplay.default_for(slot))
	var keys: Dictionary = {}
	for entry: GearDisplay.Entry in entries:
		keys[entry.icon_key] = true
		var icon: Control = GearIcon.create(entry, 64.0)
		add_child_autofree(icon)
		icon.queue_redraw()
	await wait_process_frames(2)
	assert_eq(keys.size(), 12, "twelve distinct icon keys")
	assert_eq(GearIcon.tier_color(9), GearIcon.TIER_COLORS[3], "tier is clamped")


# --- Typed Pack popup: 50 Pack cells, 24 Shared Stash cells, select-then-act --------

func _typed_items(count: int, first_id: int = 1) -> Array:
	var items: Array = []
	for index: int in count:
		var family := "sword" if index % 2 == 0 else "wand"
		items.append({"item_instance_id": "item_%d" % (first_id + index),
			"template_id": "w1_starter_" + family, "slot_id": "weapon", "tier": 1,
			"quality_id": "bronze", "weapon_family": family})
	return items


func _typed_model(pack: int, stash: int = 0, state: String = "MENU") -> Dictionary:
	return {"v101": true, "app_state": state, "equipment_editable": state == "MENU", "inventory": _typed_items(pack),
		"stash": _typed_items(stash, 100), "equipment": {}, "equipment_slots": V101ItemTemplate.SLOT_ORDER.duplicate(),
		"stats": {"max_hp": 100, "physical_atk": 20, "magic_atk": 0, "physical_def": 5, "magic_def": 4}}


func _detail(id: String, equipped: Dictionary = {}, quote: Dictionary = {}) -> Dictionary:
	var family := "sword" if int(id.trim_prefix("item_")) % 2 == 1 else "wand"
	var row := {"item_instance_id": id, "template_id": "w1_starter_" + family, "slot_id": "weapon", "tier": 1,
		"quality_id": "bronze", "weapon_family": family, "affixes": [],
		"main_rolls": [{"affix_id": "", "stat_id": "physical_atk", "kind": "flat", "value": 21}]}
	var detail := {"selected": row, "equipped": equipped}
	if not quote.is_empty():
		detail["salvage_quote"] = quote
	return detail


## Wires a fake composition root: selecting a cell asks `inspect_item`, which answers through the popup.
func _popup(model: Dictionary, calls: Array[String], extra: Dictionary = {}, ready: bool = true) -> Dictionary:
	var holder := {}
	var actions := {
		"unequip": func(slot: StringName): calls.append("unequip:" + String(slot)),
		"equip": func(id: String): calls.append("equip:" + id),
		"transfer_stash": func(id: String, deposit: bool): calls.append(("store:" if deposit else "take:") + id),
		"close_pack": func(): calls.append("close"),
		"request_pack_salvage": func(_quote: Dictionary, _opener: Rect2): calls.append("salvage?"),
		"inspect_item": func(id: String):
			calls.append("inspect:" + id)
			holder["present"].call(extra.get("detail_for", func(item: String) -> Dictionary: return _detail(item)).call(id)),
	}
	actions.merge(extra.get("actions", {}), true)
	var built: Dictionary = PackPopup.build(model, ready, Widgets.new(), actions)
	holder["present"] = built["inspect"]
	add_child_autofree(built["root"])
	return built


func _notice_text(notice: Control) -> String:
	return ((notice.get_child(0) as Control).get_child(1) as Label).text


func _chip_text(root: Node, chip_name: String) -> String:
	return ((root.find_child(chip_name, true, false) as Control).get_child(0) as Label).text


func test_pack_grid_always_has_fifty_slots() -> void:
	assert_eq(PackPopup.COLUMNS, 10)
	assert_eq(PackPopup.PACK_CELLS / PackPopup.COLUMNS, 5, "Fifty bag cells form ten columns and five rows.")
	assert_eq(PackPopup.PACK_CELLS, 50)
	assert_eq(PackPopup.PACK_CELLS, V101ProfileItems.PACK_CAPACITY)
	assert_eq(PackPopup.STASH_CELLS, V101ProfileItems.SHARED_STASH_CAPACITY)
	for count: int in [0, 1, 7, 29, 30, 49, 50]:
		var calls: Array[String] = []
		var root: Control = _popup(_typed_model(count), calls)["root"]
		var grid := root.find_child("PackGrid", true, false) as GridContainer
		assert_eq(grid.columns, 10, "%d items use the compact 10-column Pack." % count)
		assert_eq(grid.get_meta("slots"), 50, "%d items always show 50 cells" % count)
		assert_eq((root.find_child("PackGridSlots", true, false) as Control).get("slots"), 50)
		assert_eq(grid.get_child_count(), 50, "Each Pack slot can receive a drop.")
		assert_eq(root.find_children("Item_*", "Button", true, false).size(), count)
		assert_eq(_chip_text(root, "CapacityChip"), "%d / 50" % count)


## The popup in a SubViewport of an exact size, as the real screen lays it out.
func _in_viewport(size: Vector2i, model: Dictionary, calls: Array[String]) -> Dictionary:
	var viewport := SubViewport.new()
	viewport.size = size
	viewport.disable_3d = true
	add_child_autofree(viewport)
	var holder := {}
	var actions := {
		"unequip": func(_slot: StringName): pass, "equip": func(_id: String): pass,
		"transfer_stash": func(id: String, deposit: bool): calls.append(("store:" if deposit else "take:") + id),
		"close_pack": func(): calls.append("close"),
	}
	var built: Dictionary = PackPopup.build(model, true, Widgets.new(), actions)
	viewport.add_child(built["root"])
	await wait_process_frames(3)
	built["viewport"] = viewport
	return built


func test_cells_are_large_targets_with_a_large_icon_at_1080() -> void:
	var calls: Array[String] = []
	var built := await _in_viewport(Vector2i(1920, 1080), _typed_model(3, 2), calls)
	var root: Control = built["root"]
	var cell := root.find_child("Item_item_2", true, false) as Button
	var icon := cell.find_child("ItemIcon", true, false) as Control
	assert_gte(cell.size.x, 80.0, "A cell is about 80-96 px, not the old 60 px.")
	assert_lte(cell.size.x, 96.0)
	assert_eq(cell.size.x, cell.size.y, "Cells are square.")
	assert_gte(icon.size.x, 50.0, "Owner decision 2026-12-19 (FINAL_W2_PLAN.md delta): Pack icons stay large, superseding the 30x30 px lock.")
	assert_eq(icon.size.x, roundf(cell.size.x * 0.64), "Whole-pixel icon inside the cell.")
	assert_true(cell.get_global_rect().encloses(icon.get_global_rect()))
	assert_eq(cell.focus_mode, Control.FOCUS_ALL)
	assert_null(cell.find_child("ItemCopyNumber", true, false))
	assert_false(cell.tooltip_text.contains("#"))
	assert_almost_eq(icon.get_global_rect().get_center().y, cell.get_global_rect().get_center().y, 1.0)


func test_popup_covers_most_of_the_viewport_and_fits_both_resolutions() -> void:
	for size: Vector2i in [Vector2i(1920, 1080), Vector2i(1280, 720)]:
		for state: String in ["MENU", "RUNNING"]:
			var calls: Array[String] = []
			var built := await _in_viewport(size, _typed_model(50, 24, state), calls)
			var view_rect := Rect2(Vector2.ZERO, Vector2(size))
			var panel := built["panel"] as Control
			var surface := panel.get_global_rect().grow_individual(22.0, 16.0, 22.0, 16.0)
			var label := "%s %s" % [size, state]
			assert_true(view_rect.encloses(surface), "The whole surface is on screen at " + label)
			assert_gte(surface.size.x, size.x * 0.85, "At least 85% wide at " + label)
			assert_lte(surface.size.x, size.x * 0.90, "At most 90% wide at " + label)
			assert_gte(surface.size.y, size.y * 0.85, "At least 85% tall at " + label)
			assert_lt(surface.get_center().distance_to(view_rect.get_center()), 4.0, "Centred at " + label)
			var cell := (built["root"] as Control).find_child("Item_item_2", true, false) as Control
			assert_true(view_rect.encloses(cell.get_global_rect()), "Cells are on screen at " + label)
			var last := (built["root"] as Control).find_child("Item_item_50", true, false) as Control
			var pack_scroll := built["scroll"] as ScrollContainer
			pack_scroll.ensure_control_visible(last)
			await wait_process_frames(2)
			assert_true(pack_scroll.get_global_rect().encloses(last.get_global_rect()), "Reach slot 50 by scrolling at " + label)
			if state == "MENU":
				assert_true(PackPopup.select_tab(built["root"], &"stash"), "Stash is a separate reachable view.")
				var stash_last := (built["root"] as Control).find_child("StashItem_item_123", true, false) as Control
				var stash_scroll := (built["root"] as Control).find_child("StashScroll", true, false) as ScrollContainer
				stash_scroll.ensure_control_visible(stash_last)
				await wait_process_frames(2)
				assert_true(stash_scroll.get_global_rect().encloses(stash_last.get_global_rect()),
					"Reach the 24th Stash cell by scrolling at " + label)
			# Nothing inside may overhang the popup: columns and the whole body stay within the content box.
			var body := (built["root"] as Control).find_child("PackBody", true, false) as Control
			assert_true(panel.get_global_rect().grow(1.0).encloses(body.get_global_rect()), "Body inside the popup at " + label)
			if size.x == 1920:
				assert_gte(cell.size.x, 80.0 if state == "MENU" else 90.0, "Large cells at 1080p " + label)


func test_layout_rule_is_pure_and_monotonic() -> void:
	var big := PackPopup.layout_for(Vector2(1920, 1080), true)
	var small := PackPopup.layout_for(Vector2(1280, 720), true)
	var battle := PackPopup.layout_for(Vector2(1920, 1080), false)
	assert_gte(big["cell"], 80.0)
	assert_lte(big["cell"], PackPopup.CELL_MAX)
	assert_gte(small["cell"], PackPopup.CELL_MIN)
	assert_lt(small["cell"], big["cell"], "A smaller viewport shrinks cells instead of overflowing.")
	assert_gte(battle["cell"], big["cell"], "Battle has no Stash and may use larger cells.")
	assert_eq(PackPopup.layout_for(Vector2(1920, 1080), true), big, "Same input, same geometry.")
	for geometry: Dictionary in [big, small, battle]:
		var content: Vector2 = geometry["content"]
		var columns: float = geometry["grid_width"] + geometry["equipment_width"] + PackPopup.MIDDLE_MIN_WIDTH + 2.0 * PackPopup.COLUMN_GAP
		assert_lte(columns, content.x, "Three columns fit the content box.")


func test_cells_keep_identity_without_copy_labels_quality_tint_and_only_the_newest_marker() -> void:
	var calls: Array[String] = []
	var model := _typed_model(3)
	model["inventory"][0]["quality_id"] = "gold"
	var built: Dictionary = PackPopup.build(model, true, Widgets.new(), {"unequip": Callable(), "equip": Callable()}, "item_3")
	var root: Control = built["root"]
	add_child_autofree(root)
	for id: String in ["item_1", "item_2", "item_3"]:
		var cell := root.find_child("Item_" + id, true, false)
		assert_eq(cell.get_meta("item_id"), id)
		assert_null(cell.find_child("ItemCopyNumber", true, false))
	assert_eq(root.find_children("NewLoot_*", "Control", true, false).size(), 1)
	assert_eq((root.find_child("NewLoot_item_3", true, false) as Label).text, "NEW")
	assert_not_null(root.find_child("NewLoot_item_3", true, false))
	assert_null(root.find_child("NewLoot_item_1", true, false))
	var gold: Color = root.find_child("Item_item_1", true, false).get("tint")
	var bronze: Color = root.find_child("Item_item_2", true, false).get("tint")
	assert_ne(gold, bronze, "Quality tints the cell frame.")
	var frames: Dictionary = (root.find_child("PackGridSlots", true, false) as Control).get("frames")
	assert_ne(frames[0], frames[1], "The backdrop draws a different frame for each quality.")
	assert_eq(calls, [])


func test_empty_slots_are_drop_targets_with_no_keyboard_focus() -> void:
	var calls: Array[String] = []
	var root: Control = _popup(_typed_model(2), calls)["root"]
	var backdrop := root.find_child("PackGridSlots", true, false) as Control
	assert_not_null(backdrop)
	assert_eq(backdrop.mouse_filter, Control.MOUSE_FILTER_IGNORE)
	assert_eq(backdrop.focus_mode, Control.FOCUS_NONE)
	assert_eq(root.find_child("PackGrid", true, false).get_child_count(), 50)
	var target := root.find_child("EmptyPackCell_3", true, false) as Control
	assert_eq(target.focus_mode, Control.FOCUS_NONE)
	assert_true(target.call("_can_drop_data", Vector2.ZERO, {"pack_character": "", "pack_item": "item_2"}))
	assert_false(target.call("_can_drop_data", Vector2.ZERO, {"pack_character": "", "pack_item": "stashed"}))


func test_stash_is_a_six_by_four_grid_only_in_the_menu() -> void:
	var calls: Array[String] = []
	var root: Control = _popup(_typed_model(2, 5), calls)["root"]
	var grid := root.find_child("StashGrid", true, false) as GridContainer
	assert_eq(grid.columns, 6, "Stash retains six columns and 24 real slots.")
	assert_eq(grid.get_meta("slots"), 24)
	assert_eq((root.find_child("StashGridSlots", true, false) as Control).get("slots"), 24)
	assert_eq(grid.get_child_count(), 5)
	assert_eq(root.find_children("StashItem_*", "Button", true, false).size(), 5)
	assert_string_contains((root.find_child("SharedStashHeading", true, false) as Label).text, "5 / 24")
	var battle: Control = _popup(_typed_model(2, 5, "RUNNING"), calls)["root"]
	assert_null(battle.find_child("StashGrid", true, false), "Stash is menu-only.")
	assert_null(battle.find_child("SharedStashHeading", true, false))


func test_selecting_a_cell_shows_the_same_slot_compare_and_actions_for_that_item() -> void:
	var calls: Array[String] = []
	var model := _typed_model(3)
	model["equipment"] = {"weapon": _typed_items(1, 9)[0]}
	var equipped: Dictionary = _detail("item_9")["selected"]
	var built := _popup(model, calls, {"detail_for": func(id: String) -> Dictionary:
		return _detail(id, equipped, {"item_id": id, "gold": 1, "cogs": 1, "keep_weapon": false})},
		)
	var root: Control = built["root"]
	assert_null(root.find_child("Equip_item_2", true, false), "Nothing is selected yet.")
	assert_false((root.find_child("ItemActions", true, false) as Control).visible)
	(root.find_child("Item_item_2", true, false) as Button).pressed.emit()
	assert_eq(calls, ["inspect:item_2"])
	assert_false((root.find_child("SelectedItemRolls", true, false) as Label).text.contains("#"))
	assert_false((root.find_child("EquippedItemRolls", true, false) as Label).text.contains("#"))
	assert_eq(PackPopup.selection(root)["selected"]["item_instance_id"], "item_2")
	assert_eq(PackPopup.selection(root)["equipped"]["item_instance_id"], "item_9")
	var equip := root.find_child("Equip_item_2", true, false) as Button
	assert_eq(equip.text, "SWAP", "An occupied slot swaps.")
	assert_not_null(root.find_child("Deposit_item_2", true, false))
	var more := root.find_child("MoreActions", true, false) as Button
	assert_not_null(more)
	assert_false((root.find_child("Deposit_item_2", true, false) as Button).is_visible_in_tree())
	more.pressed.emit()
	assert_true((root.find_child("Deposit_item_2", true, false) as Button).is_visible_in_tree())
	var salvage := root.find_child("OpenPackSalvage", true, false) as Button
	assert_true(salvage.visible)
	assert_not_null(salvage.icon)
	assert_eq(salvage.text, "")
	assert_string_contains(salvage.tooltip_text, "Salvage for")
	assert_null(root.find_child("Equip_item_1", true, false), "Only the selected item has actions.")
	equip.pressed.emit()
	(root.find_child("Deposit_item_2", true, false) as Button).pressed.emit()
	assert_eq(calls, ["inspect:item_2", "equip:item_2", "store:item_2"])
	# Focusing the same selected cell again does not ask the read-only inspection twice.
	(root.find_child("Item_item_2", true, false) as Button).pressed.emit()
	assert_eq(calls.size(), 3)
	(root.find_child("Item_item_3", true, false) as Button).pressed.emit()
	assert_null(root.find_child("Equip_item_2", true, false))
	assert_not_null(root.find_child("Equip_item_3", true, false))


func test_last_weapon_guard_replaces_salvage_with_a_disabled_keep_caption() -> void:
	var calls: Array[String] = []
	var built := _popup(_typed_model(1), calls, {"detail_for": func(id: String) -> Dictionary:
		return _detail(id, {}, {"item_id": id, "gold": 1, "cogs": 1, "keep_weapon": true})})
	var root: Control = built["root"]
	(root.find_child("Item_item_1", true, false) as Button).pressed.emit()
	var salvage := root.find_child("OpenPackSalvage", true, false) as Button
	assert_eq(salvage.text, "KEEP LAST WEAPON")
	assert_true(salvage.disabled)
	assert_eq(salvage.focus_mode, Control.FOCUS_NONE)


func test_salvage_request_carries_the_exact_selected_quote_and_confirmation_replaces_the_card() -> void:
	var calls: Array[String] = []
	var quote := {"item_id": "item_2", "gold": 1, "cogs": 1, "keep_weapon": false}
	var requests: Array = []
	var built := _popup(_typed_model(2), calls, {
		"detail_for": func(id: String) -> Dictionary: return _detail(id, {}, {"item_id": id, "gold": 1, "cogs": 1, "keep_weapon": false}),
		"actions": {"request_pack_salvage": func(selected: Dictionary, opener: Rect2) -> void: requests.append([selected, opener])}})
	var root: Control = built["root"]
	(root.find_child("Item_item_2", true, false) as Button).pressed.emit()
	(root.find_child("OpenPackSalvage", true, false) as Button).pressed.emit()
	assert_eq(requests.size(), 1)
	assert_eq(requests[0][0]["item_id"], quote["item_id"])
	var prompt_model := _typed_model(2)
	prompt_model["salvage_confirmation"] = {"item_id": "item_2", "template_id": "w1_starter_wand", "quality_id": "bronze",
		"gold": 1, "cogs": 1, "action_id": 5}
	var confirming: Control = _popup(prompt_model, calls, {"actions": {"request_pack_salvage": func(_q: Dictionary, _r: Rect2): pass,
		"confirm_pack_salvage": func(token: int): calls.append("confirm:%d" % token),
		"cancel_pack_salvage": func(token: int): calls.append("cancel:%d" % token)}})["root"]
	assert_not_null(confirming.find_child("PackSalvageConfirmation", true, false))
	assert_false((confirming.find_child("ItemDetail", true, false) as Control).visible)
	var quote_label := confirming.find_child("PackSalvageQuote", true, false) as Label
	assert_eq(quote_label.get_meta("item_id"), "item_2")
	assert_false(quote_label.text.contains("#"))
	(confirming.find_child("CancelPackSalvage", true, false) as Button).pressed.emit()
	(confirming.find_child("ConfirmPackSalvage", true, false) as Button).pressed.emit()
	assert_eq(calls.slice(-2), ["cancel:5", "confirm:5"])


func test_a_selected_stash_cell_offers_take_and_a_full_pack_blocks_it() -> void:
	var calls: Array[String] = []
	var root: Control = _popup(_typed_model(2, 3), calls)["root"]
	(root.find_child("StashItem_item_100", true, false) as Button).pressed.emit()
	var take := root.find_child("Withdraw_item_100", true, false) as Button
	assert_false(take.disabled)
	take.pressed.emit()
	assert_eq(calls, ["inspect:item_100", "take:item_100"])
	assert_null(root.find_child("Deposit_item_100", true, false))
	var full: Control = _popup(_typed_model(50, 3), calls)["root"]
	(full.find_child("StashItem_item_100", true, false) as Button).pressed.emit()
	var blocked := full.find_child("Withdraw_item_100", true, false) as Button
	assert_true(blocked.disabled)
	assert_eq(blocked.tooltip_text, "Pack is full.")
	assert_eq(blocked.focus_mode, Control.FOCUS_NONE)


func test_full_pack_and_full_stash_keep_their_exact_notices() -> void:
	var calls: Array[String] = []
	var full_pack: Control = _popup(_typed_model(50), calls)["root"]
	assert_eq(full_pack.find_child("CapacityChip", true, false).theme_type_variation, &"ChipDanger")
	var pack_hint := full_pack.find_child("TypedPackCapacityHint", true, false) as Control
	assert_eq(_notice_text(pack_hint), "Pack full. Drops stay on the floor.", "The on-screen notice is one short line.")
	assert_string_contains(pack_hint.tooltip_text, "(at most 20; the oldest goes first). Store an item in Shared Stash or salvage one to make room.")
	var both: Control = _popup(_typed_model(50, 24), calls)["root"]
	assert_string_contains((both.find_child("TypedPackCapacityHint", true, false) as Control).tooltip_text,
		"Shared Stash is also full.")
	var both_hint := both.find_child("SharedStashFullHint", true, false) as Control
	assert_eq(_notice_text(both_hint), "Shared Stash and Pack are full.")
	assert_string_contains(both_hint.tooltip_text, "TAKE needs a free Pack slot.")
	var stash_only := _typed_model(5, 24)
	var hint_root: Control = _popup(stash_only, calls)["root"]
	var stash_hint := hint_root.find_child("SharedStashFullHint", true, false) as Control
	assert_eq(_notice_text(stash_hint), "Shared Stash is full.")
	assert_string_contains(stash_hint.tooltip_text, "Take an item to make space.")
	(hint_root.find_child("Item_item_2", true, false) as Button).pressed.emit()
	var store := hint_root.find_child("Deposit_item_2", true, false) as Button
	assert_true(store.disabled)
	assert_eq(store.tooltip_text, "Shared Stash is full.")
	var reward: Dictionary = _typed_model(5, 24)
	reward["w2_reward_mode"] = "approved_trial"
	var header_hint: Control = _popup(reward, calls)["root"]
	assert_eq(header_hint.find_children("SharedStashFullHint", "Control", true, false).size(), 1)
	assert_eq(header_hint.find_child("SharedStashFullHint", true, false).get_parent().name, "PackAndEquipment",
		"With Pack room the reward trial warns at the header, not twice.")


func test_live_battle_gear_equip_and_weapon_swap_keep_distinct_actions() -> void:
	var calls: Array[String] = []
	var model := _typed_model(2, 0, "RUNNING")
	model["equipment"] = {"weapon": _typed_items(1, 9)[0]}
	model["live_weapon_enabled"] = true
	model["equipment_editable"] = true
	var swaps: Array[String] = []
	var actions := {"capture_live_weapon_swap": func(id: String) -> Callable: return func(): swaps.append(id)}
	var root: Control = _popup(model, calls, {"actions": actions})["root"]
	assert_null(root.find_child("StashGrid", true, false))
	(root.find_child("Item_item_2", true, false) as Button).pressed.emit()
	assert_null(root.find_child("Deposit_item_2", true, false), "Store is menu-only.")
	var swap := root.find_child("Equip_item_2", true, false) as Button
	assert_eq(swap.text, "SWAP")
	assert_false(swap.disabled)
	assert_eq(swap.tooltip_text, "Swap after the current action.")
	swap.pressed.emit()
	assert_eq(swaps, ["item_2"], "The captured live action runs, not the menu equip.")
	assert_false(calls.has("equip:item_2"))
	(root.find_child("Slot_weapon", true, false) as Button).pressed.emit()
	var stow := root.find_child("Unequip_weapon", true, false) as Button
	assert_true(stow.disabled)
	assert_eq(stow.tooltip_text, "Swap weapons in battle.")
	var queued_model := model.duplicate(true)
	queued_model["live_weapon_pending_item"] = "item_2"
	var queued_root: Control = _popup(queued_model, calls, {"actions": actions})["root"]
	(queued_root.find_child("Item_item_2", true, false) as Button).pressed.emit()
	var queued := queued_root.find_child("Equip_item_2", true, false) as Button
	assert_eq(queued.text, "QUEUED")
	assert_true(queued.disabled)
	assert_string_contains((queued_root.find_child("PackLoadoutGuide", true, false) as Label).text, "Swap queued")
	model["inventory"][1]["slot_id"] = "helmet"
	var armor_root: Control = _popup(model, calls, {"actions": actions})["root"]
	(armor_root.find_child("Item_item_2", true, false) as Button).pressed.emit()
	var equip := armor_root.find_child("Equip_item_2", true, false) as Button
	assert_false(equip.disabled)
	equip.pressed.emit()
	assert_has(calls, "equip:item_2")


func test_commands_are_disabled_when_the_profile_is_not_ready_but_cells_still_exist() -> void:
	var calls: Array[String] = []
	var root: Control = _popup(_typed_model(2), calls, {}, false)["root"]
	assert_eq(root.find_child("PackGrid", true, false).get_meta("slots"), 50)
	(root.find_child("Item_item_1", true, false) as Button).pressed.emit()
	var equip := root.find_child("Equip_item_1", true, false) as Button
	assert_true(equip.disabled)
	assert_eq(equip.focus_mode, Control.FOCUS_NONE)


func test_close_button_and_default_focus() -> void:
	var calls: Array[String] = []
	var root: Control = _popup(_typed_model(3), calls)["root"]
	assert_eq(PackPopup.default_focus(root), root.find_child("PackClose", true, false), "The initial focus does not open a comparison card.")
	(root.find_child("PackClose", true, false) as Button).pressed.emit()
	assert_eq(calls, ["close"])
	var empty: Control = _popup(_typed_model(0), calls)["root"]
	assert_eq(PackPopup.default_focus(empty), empty.find_child("PackClose", true, false))
	assert_eq(empty.find_child("PackScrim", true, false).mouse_filter, Control.MOUSE_FILTER_STOP, "The scrim blocks the screen behind it.")


func _tab(shift: bool = false) -> InputEventKey:
	var event := InputEventKey.new()
	event.keycode = KEY_TAB
	event.physical_keycode = KEY_TAB
	event.shift_pressed = shift
	event.pressed = true
	return event


func test_tab_moves_between_new_navigation_zones_and_arrows_walk_the_grid() -> void:
	var calls: Array[String] = []
	var root: Control = _popup(_typed_model(6, 2), calls, {"actions": {"open_pack_skills": func(): pass}})["root"]
	await wait_process_frames(2)
	var close := root.find_child("PackClose", true, false) as Button
	close.grab_focus()
	close.gui_input.emit(_tab())
	assert_eq(get_viewport().gui_get_focus_owner(), root.find_child("BagTab", true, false))
	get_viewport().gui_get_focus_owner().gui_input.emit(_tab())
	assert_eq(get_viewport().gui_get_focus_owner(), root.find_child("StashTab", true, false))
	get_viewport().gui_get_focus_owner().gui_input.emit(_tab())
	assert_eq(get_viewport().gui_get_focus_owner(), root.find_child("PackSkills", true, false))
	var first := root.find_child("Item_item_1", true, false) as Button
	first.grab_focus()
	first.pressed.emit()
	first.gui_input.emit(_tab())
	var scroll := root.find_child("ItemComparisonScroll", true, false) as Control
	# The new actual weapon-kit body is scrollable; it is reachable before the action.
	if get_viewport().gui_get_focus_owner() == scroll:
		scroll.gui_input.emit(_tab())
	assert_eq(get_viewport().gui_get_focus_owner(), root.find_child("Equip_item_1", true, false),
		"Tab reaches the deliberate item's primary action after Enter pins its card.")
	# Arrow navigation walks all ten columns with the real GridContainer column count.
	first.grab_focus()
	var walked: Array[String] = [String(first.name)]
	for step: int in 5:
		var next := get_viewport().gui_get_focus_owner().find_valid_focus_neighbor(SIDE_RIGHT)
		assert_not_null(next)
		next.grab_focus()
		walked.append(String(next.name))
	assert_eq(walked, ["Item_item_1", "Item_item_2", "Item_item_3", "Item_item_4", "Item_item_5", "Item_item_6"])


func test_stat_strip_keeps_numbers_and_distinct_semantic_icons() -> void:
	var stats := {"max_hp": 217, "physical_atk": 54, "magic_atk": 17, "physical_def": 26, "magic_def": 13}
	var model := _typed_model(0)
	model.merge({"w2_playtest": true, "stats": stats}, true)
	var calls: Array[String] = []
	var panel: Control = _popup(model, calls)["panel"]
	var strip := panel.find_child("StatRow", true, false) as Control
	assert_eq(strip.get("values"), [["max_hp", 217], ["physical_atk", 54], ["magic_atk", 17],
		["physical_def", 26], ["magic_def", 13]])
	assert_string_contains(strip.tooltip_text, "P ATK 54")
	strip.size.x = 500.0
	assert_eq(strip.call("_get_tooltip", Vector2(250, 20)), "Magic attack  ·  17")
	var expected := {"max_hp": "hp.png", "physical_atk": "sword.png", "magic_atk": "staff.png",
		"physical_def": "icon_shield_physical.svg", "magic_def": "icon_shield_magic.svg"}
	var hud_row := HBoxContainer.new()
	add_child_autofree(hud_row)
	Widgets.new().build_stat_chips(hud_row, stats, true, true, true)
	var seen: Dictionary = {}
	for stat_id: String in expected:
		var texture := Widgets.icon(String(PackPopup.STAT_ICONS[stat_id]))
		assert_not_null(texture, stat_id)
		var hud_chip := hud_row.get_node("Stat_" + stat_id)
		var hud_icon := hud_chip.find_child("Icon", true, false) as TextureRect
		assert_same(hud_icon.texture, texture, "HUD and Pack agree about " + stat_id)
		if texture != null:
			assert_eq(texture.resource_path.get_file(), expected[stat_id])
			seen[texture.resource_path] = true
	assert_eq(seen.size(), 5, "Five different glyphs.")
	assert_eq(strip.mouse_filter, Control.MOUSE_FILTER_PASS)


func test_combat_popup_has_the_stat_strip_and_all_eight_slot_cards() -> void:
	var stats := {"max_hp": 1850, "physical_atk": 420, "magic_atk": 375, "physical_def": 113, "magic_def": 90}
	var model := _typed_model(0, 0, "RUNNING")
	model.merge({"w2_playtest": true, "stats": stats}, true)
	var calls: Array[String] = []
	var panel: Control = _popup(model, calls)["panel"]
	var strip := panel.find_child("StatRow", true, false) as Control
	assert_lte(strip.get_combined_minimum_size().y, 56.0, "Keep the stat strip to one line.")
	assert_eq(strip.get("values")[1], ["physical_atk", 420])
	assert_eq(panel.find_children("Slot_*", "Button", true, false).size(), V101ItemTemplate.SLOT_ORDER.size())


func _walk(node: Node, found: Array[Node]) -> void:
	found.append(node)
	for child: Node in node.get_children():
		_walk(child, found)


func test_popup_is_light_no_per_cell_panels_theme_overrides_or_per_frame_work() -> void:
	var calls: Array[String] = []
	var root: Control = _popup(_typed_model(50, 24), calls)["root"]
	var nodes: Array[Node] = []
	_walk(root, nodes)
	# A button and icon per occupied cell, the fixed chrome and active Stash tools.
	assert_lt(nodes.size(), 74 * 2 + 124, "Node budget for a full Pack and Stash.")
	var empty: Control = _popup(_typed_model(5, 0), calls)["root"]
	var empty_nodes: Array[Node] = []
	_walk(empty, empty_nodes)
	assert_lt(empty_nodes.size(), 170, "A typical Pack of five items.")
	var cell := root.find_child("Item_item_1", true, false) as Button
	assert_false(cell.has_theme_stylebox_override("normal"), "No per-cell normal/hover/pressed boxes.")
	assert_false(cell.has_theme_stylebox_override("hover"))
	assert_true(cell.flat)
	assert_eq(cell.get_theme_stylebox("focus"), (root.find_child("Item_item_2", true, false) as Button).get_theme_stylebox("focus"),
		"Cells share one focus box.")
	assert_eq(cell.get_child_count(), 1, "Only the icon belongs inside a plain item button.")
	for node: Node in nodes:
		assert_false(node.is_processing() or node.is_physics_processing(), "No per-frame work: " + String(node.name))


func test_selection_restyles_in_place_without_rebuilding_cells() -> void:
	var calls: Array[String] = []
	var built := _popup(_typed_model(6), calls)
	var root: Control = built["root"]
	var first := root.find_child("Item_item_1", true, false) as Button
	var second := root.find_child("Item_item_2", true, false) as Button
	var backdrop := root.find_child("PackGridSlots", true, false) as Control
	var before: Dictionary = backdrop.get("frames").duplicate()
	first.pressed.emit()
	var frames: Dictionary = backdrop.get("frames")
	assert_ne(frames[0], before.get(0), "The selected cell gets the gold frame.")
	second.pressed.emit()
	assert_true(is_instance_valid(first) and root.find_child("Item_item_1", true, false) == first, "Same cell nodes.")
	assert_eq(backdrop.get("frames")[0], before[0], "The previous selection returns to its quality frame.")
	assert_ne(backdrop.get("frames")[1], before[1])




# --- Item icons: every registered weapon family draws its real icon, the Slingshot included -----

const FAMILY_ICONS: Dictionary = {
	&"sword": "res://assets/characters/equipment/w2_refresh/sunedge_r03_icon.png",
	&"wand": "res://assets/characters/equipment/w2_refresh/emberwood_r03_icon.png",
	&"gloves": "res://assets/characters/equipment/w2_refresh/emberguard_gauntlets_r04_icon.png",
	&"dagger": "res://assets/characters/equipment/w2_refresh/shadow_dagger_r03_icon.png",
	&"slingshot": "res://assets/characters/equipment/w2_refresh/wooden_slingshot_r02_icon.png",
}


func _trial_look(family: StringName) -> GearDisplay.Entry:
	var id := V101W2TrialWeaponDefinitions.schema2_template_id(family)
	var look := GearDisplay.describe(id, &"weapon")
	look.known = true
	look.tier = 1
	return look


func test_every_trial_family_icon_resolves_to_its_registered_texture_and_none_falls_back_to_text() -> void:
	for family: StringName in FAMILY_ICONS:
		var icon: Control = GearIcon.create(_trial_look(family), 56.0)
		add_child_autofree(icon)
		var texture: Texture2D = icon.call("registered_icon_texture")
		assert_not_null(texture, "%s has a registered icon" % family)
		if texture != null:
			assert_eq(texture.resource_path, FAMILY_ICONS[family], String(family))
			assert_eq(texture.get_size(), Vector2(128, 128))
		assert_eq(icon.call("placeholder_text"), "", "%s shows art, not a text marker" % family)


func test_bronze_silver_and_gold_share_the_exact_trial_icon() -> void:
	var calls: Array[String] = []
	var model := _typed_model(0)
	var id := 1
	for family: StringName in FAMILY_ICONS:
		for quality: String in ["bronze", "silver", "gold"]:
			model.inventory.append({"item_instance_id": "item_%d" % id,
				"template_id": String(V101W2TrialWeaponDefinitions.schema2_template_id(family)),
				"slot_id": "weapon", "tier": 1, "quality_id": quality, "weapon_family": String(family)})
			id += 1
	var root: Control = _popup(model, calls)["root"]
	id = 1
	for family: StringName in FAMILY_ICONS:
		var expected := GearIcon.trial_family_icon(family)
		assert_not_null(expected)
		for quality: String in ["bronze", "silver", "gold"]:
			var cell := root.find_child("Item_item_%d" % id, true, false) as Button
			assert_not_null(cell)
			if cell != null:
				var icon := cell.find_child("ItemIcon", true, false)
				assert_same(icon.call("registered_icon_texture"), expected)
				assert_string_contains(cell.tooltip_text, quality.capitalize() + " · Tier I")
			id += 1


func test_a_missing_slingshot_registration_fails_closed_to_its_own_marker_not_another_weapon() -> void:
	var ghost: Control = GearIcon.create(_trial_look(&"slingshot"), 56.0, true)
	add_child_autofree(ghost)
	assert_null(ghost.call("registered_icon_texture"), "An empty-slot ghost never shows an item's art.")
	var unknown := _trial_look(&"slingshot")
	unknown.known = false
	var other: Control = GearIcon.create(unknown, 56.0)
	add_child_autofree(other)
	assert_null(other.call("registered_icon_texture"))


func test_slingshot_icon_is_drawn_in_the_pack_grid_stash_and_equipment_slot() -> void:
	var calls: Array[String] = []
	var model := _typed_model(2, 1)
	var slingshot := {"item_instance_id": "item_7", "template_id": "w2_trial_v2_slingshot", "slot_id": "weapon",
		"tier": 1, "quality_id": "bronze", "weapon_family": "slingshot"}
	model["inventory"][1] = slingshot.duplicate()
	model["inventory"][1]["item_instance_id"] = "item_2"
	model["stash"][0] = slingshot.duplicate()
	model["stash"][0]["item_instance_id"] = "item_100"
	model["equipment"] = {"weapon": slingshot}
	var root: Control = _popup(model, calls)["root"]
	for holder: String in ["Item_item_2", "StashItem_item_100", "Slot_weapon"]:
		var icon := root.find_child(holder, true, false).find_child("ItemIcon", true, false) as Control
		var texture: Texture2D = icon.call("registered_icon_texture")
		assert_not_null(texture, holder)
		if texture != null:
			assert_eq(texture.resource_path, FAMILY_ICONS[&"slingshot"], holder)
		assert_eq(icon.call("placeholder_text"), "", holder)
	# The selected-item detail and the compare column draw the same icon.
	(root.find_child("Item_item_2", true, false) as Button).pressed.emit()
	var selected := root.find_child("SelectedItemHeader", true, false)
	assert_not_null(selected.find_child("DetailIcon", true, false))


func test_shared_plate_and_frame_resources_are_reused() -> void:
	assert_eq(GearIcon.plate_box(Color("6a9ad8")), GearIcon.plate_box(Color("6a9ad8")))
	assert_ne(GearIcon.plate_box(Color("6a9ad8")), GearIcon.plate_box(Color("b48cff")))
	var one := GearIcon.frame_box(Color("17202b"), Color("c98a4b"), 8, 2)
	assert_eq(one, GearIcon.frame_box(Color("17202b"), Color("c98a4b"), 8, 2))
	assert_not_null(one.texture)
	assert_eq(one.texture_margin_left, 12.0)


func test_comparison_shows_signed_changes_and_keeps_the_complete_rolls() -> void:
	var calls: Array[String] = []
	var model := _typed_model(3)
	var equipped: Dictionary = _detail("item_9")["selected"]
	equipped["main_rolls"] = [{"affix_id": "", "stat_id": "physical_atk", "kind": "flat", "value": 30}]
	model["equipment"] = {"weapon": equipped}
	var built := _popup(model, calls, {"detail_for": func(id: String) -> Dictionary: return _detail(id, equipped)})
	var root: Control = built["root"]
	(root.find_child("Item_item_1", true, false) as Button).pressed.emit()
	var changes := root.find_child("ItemChangeRows", true, false) as Control
	assert_true(changes.is_visible_in_tree())
	assert_eq(changes.get_child_count(), 1)
	var loss_row := changes.get_child(0) as Control
	var loss := loss_row as HBoxContainer
	assert_same((loss.get_child(0) as TextureRect).texture, Widgets.icon("stat_physical_atk"))
	assert_eq((loss.get_node("StatTitle") as Label).text, "Physical attack")
	assert_eq((loss.get_node("StatDelta") as Label).text, "-9")
	assert_string_contains(loss.tooltip_text, "Physical Atk -9")
	assert_eq((loss.get_node("StatEquipped") as Label).text, "+30")
	assert_eq((loss.get_node("StatSelected") as Label).text, "+21",
		"Changes runs from the worn value to the candidate value.")
	(root.find_child("PackShowRolls", true, false) as Button).pressed.emit()
	var selected := root.find_child("SelectedItemRolls", true, false) as Label
	assert_true(selected.is_visible_in_tree())
	assert_false(changes.is_visible_in_tree())
	assert_string_contains(selected.text, "Physical Atk: +21")
	assert_string_contains(selected.text, "SELECTED")
	var worn := root.find_child("EquippedItemRolls", true, false) as Label
	assert_string_contains(worn.text, "Physical Atk: +30")
	equipped["main_rolls"][0]["value"] = 10
	built["inspect"].call(_detail("item_3", equipped))
	var gain_row := changes.get_child(0) as Control
	var gain := gain_row as HBoxContainer
	assert_same((gain.get_child(0) as TextureRect).texture, Widgets.icon("stat_physical_atk"))
	assert_eq((gain.get_node("StatTitle") as Label).text, "Physical attack")
	assert_eq((gain.get_node("StatDelta") as Label).text, "+11")
	assert_string_contains(gain.tooltip_text, "Physical Atk +11")
	assert_eq((gain.get_node("StatEquipped") as Label).text, "+10")
	assert_eq((gain.get_node("StatSelected") as Label).text, "+21")
	built["inspect"].call({})
	assert_true(root.find_child("ItemPrompt", true, false).visible)
	assert_false(root.find_child("ItemComparison", true, false).visible)


func test_empty_slot_changes_compare_candidate_rolls_against_zero() -> void:
	var calls: Array[String] = []
	var root := _popup(_typed_model(1), calls, {"detail_for": func(id: String) -> Dictionary:
		var row: Dictionary = _detail(id)["selected"]
		row["affixes"] = [{"affix_id": "warding", "stat_id": "magic_def", "kind": "flat", "value": 5}]
		return {"selected": row, "equipped": {}}})["root"] as Control
	(root.find_child("Item_item_1", true, false) as Button).pressed.emit()
	var modes := root.find_child("ItemComparison", true, false) as Control
	var changes := root.find_child("ItemChangeRows", true, false) as Control
	assert_true(modes.is_visible_in_tree())
	assert_eq(changes.get_child_count(), 2)
	assert_eq((changes.get_child(0).get_node("StatEquipped") as Label).text, "0")
	assert_eq((changes.get_child(0).get_node("StatSelected") as Label).text, "+21")
	assert_eq((changes.get_child(1).get_node("StatEquipped") as Label).text, "0")
	assert_eq((changes.get_child(1).get_node("StatSelected") as Label).text, "+5",
		"An affix absent from the empty slot compares against zero.")


func test_tab_change_closes_a_pin_on_the_hidden_grid() -> void:
	var root := _popup(_typed_model(2, 2), [])["root"] as Control
	var view: PackPopup.View = root.get_meta("pack_view")
	view.activate_item("item_1")
	assert_true(view.card_pinned)
	assert_true(view.item_card.visible)
	assert_true(PackPopup.select_tab(root, &"stash"))
	assert_false(view.card_pinned)
	assert_false(view.item_card.visible, "A pinned Pack card cannot remain at the hidden Pack cell.")
	assert_true((root.find_child("StashTab", true, false) as Button).button_pressed)


func _pointer_at(viewport: SubViewport, point: Vector2, delta := Vector2.ZERO, held := false) -> void:
	var motion := InputEventMouseMotion.new()
	motion.position = point
	motion.global_position = point
	motion.relative = delta
	motion.button_mask = MOUSE_BUTTON_MASK_LEFT if held else 0
	viewport.push_input(motion, true)
	await wait_process_frames(2)


func _press_at(viewport: SubViewport, point: Vector2, down: bool) -> void:
	var event := InputEventMouseButton.new()
	event.position = point
	event.global_position = point
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = down
	event.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
	viewport.push_input(event, true)
	await wait_process_frames(2)


func test_weapon_filter_rejects_pointer_hover_and_drag_of_dim_wearable_only() -> void:
	var model := _typed_model(2)
	model.inventory[1].slot_id = "helmet"
	var built := await _in_viewport(Vector2i(1920, 1080), model, [])
	var root: Control = built.root
	var viewport: SubViewport = built.viewport
	var view: PackPopup.View = root.get_meta("pack_view")
	var wearable := root.find_child("Item_item_2", true, false) as Button
	var cell_point := wearable.get_global_rect().get_center()
	var offset := Vector2(22.0, 0.0)
	for filtering: bool in [true, false]:
		var filter := root.find_child("PackFilter_weapons" if filtering else "PackFilter_all", true, false) as Button
		var tab_point := filter.get_global_rect().get_center()
		await _pointer_at(viewport, tab_point)
		await _press_at(viewport, tab_point, true)
		await _press_at(viewport, tab_point, false)
		assert_eq(wearable.disabled, filtering)
		await _pointer_at(viewport, cell_point)
		assert_eq(view.card_id == "item_2", not filtering,
			"Only a matching item may prepare a read-only hover projection.")
		assert_false(view.item_card.visible, "Hover must not displace the equipment controls.")
		await _press_at(viewport, cell_point, true)
		await _pointer_at(viewport, cell_point + offset, offset, true)
		assert_eq(viewport.gui_is_dragging(), not filtering,
			"The same native drag can only start while the item matches its grid filter.")
		if viewport.gui_is_dragging():
			assert_eq(viewport.gui_get_drag_data().get("pack_item"), "item_2")
		await _press_at(viewport, cell_point + offset, false)


func test_hover_timeout_is_safe_after_popup_teardown() -> void:
	var built := await _in_viewport(Vector2i(1280, 720), _typed_model(2), [])
	var root := built["root"] as Control
	var view: PackPopup.View = root.get_meta("pack_view")
	view.focus_item("item_1")
	assert_eq(view.card_id, "item_1")
	assert_false(view.item_card.visible)
	view.leave_item("item_1")
	root.queue_free()
	await get_tree().create_timer(0.22).timeout
	assert_false(is_instance_valid(root))

func test_pack_chrome_shares_one_atlas_and_keeps_focus_separate() -> void:
	var regions := {}
	for state: Chrome.State in [Chrome.State.PANEL, Chrome.State.EMPTY, Chrome.State.OCCUPIED,
			Chrome.State.HOVERED, Chrome.State.SELECTED, Chrome.State.FOCUS]:
		var box := Chrome.box(state)
		var slice := box.texture as AtlasTexture
		assert_same(slice.atlas, Chrome.ATLAS)
		assert_true(slice.filter_clip)
		assert_false(regions.has(slice.region))
		regions[slice.region] = true
		assert_same(Chrome.box(state), box, "One style per state, not one per cell.")
		assert_eq(box.draw_center, state != Chrome.State.FOCUS)
	var calls: Array[String] = []
	var root: Control = _popup(_typed_model(2), calls)["root"]
	var first := root.find_child("Item_item_1", true, false) as PackPopup.CellButton
	var backdrop := first.backdrop
	assert_eq(backdrop.states[0], Chrome.State.OCCUPIED)
	assert_false(backdrop.states.has(2), "Empty slots have no stock frame or overlay state.")
	first.set_selected(true)
	assert_eq(backdrop.states[0], Chrome.State.SELECTED)
	backdrop.set_focus(0, true)
	assert_eq(backdrop.focus_index, 0)
	assert_eq(backdrop.states[0], Chrome.State.SELECTED)
	assert_eq(first.tint, PackPopup.QUALITY_TINTS["bronze"])


func test_all_eight_empty_slot_cards_bind_exact_glyphs() -> void:
	var calls: Array[String] = []
	var root: Control = _popup(_typed_model(0), calls)["root"]
	for slot: StringName in V101ItemTemplate.SLOT_ORDER:
		var card := root.find_child("Slot_" + String(slot), true, false)
		assert_not_null(card, String(slot))
		var ghost := card.find_child("ItemIcon", true, false) as PackPopup.SlotGhost
		assert_not_null(ghost, String(slot))
		assert_eq(ghost.glyph, "slot_" + String(slot))
		assert_eq(Widgets.icon(ghost.glyph).resource_path.get_file(), ghost.glyph + ".png")


func test_pack_layout_moves_exact_ids_preserves_gaps_and_admits_at_the_first_free_cell() -> void:
	const Layout = preload("res://game/presentation/screens/inventory/pack_slot_layout.gd")
	var path := "user://test_pack_slot_layout_v10_%d.cfg" % Time.get_ticks_usec()
	var layout := Layout.new("layout_test_character", 50, path)
	var original := PackedStringArray(["item_1", "item_2", "item_3"])
	layout.reconcile(original, {"helmet": "item_4"})
	assert_true(layout.arrange("item_2", 49))
	assert_true(layout.arrange("item_3", 0))
	assert_false(layout.arrange("stale", 1))
	assert_false(layout.arrange("item_3", 50))
	assert_eq(layout.slots[0], "item_3")
	assert_eq(layout.slots[1], "")
	assert_eq(layout.slots[2], "item_1")
	assert_eq(layout.slots[49], "item_2")
	var invalid := layout.slots.duplicate()
	invalid[0] = "item_1"
	assert_false(layout.set_sorted_order(invalid), "Sort may not duplicate or replace an owned ID.")
	assert_false(layout.set_sorted_order(original), "Sort may not truncate the displayed capacity.")
	assert_eq(layout.slots[0], "item_3")
	var persisted := Layout.new("layout_test_character", 50, path)
	persisted.reconcile(PackedStringArray(["item_1", "item_3", "item_4", "item_5"]), {"helmet": "item_2"})
	assert_eq(persisted.slots[0], "item_3")
	assert_eq(persisted.slots[1], "item_5")
	assert_eq(persisted.slots[2], "item_1")
	assert_eq(persisted.slots[49], "item_4")
	var another := Layout.new("another_layout_test_character", 50, path)
	another.reconcile(original, {"helmet": "item_4"})
	assert_eq(another.slots[0], "item_1")
	assert_eq(another.slots[49], "")
	DirAccess.remove_absolute(path)


func test_pack_skills_action_is_reachable_and_optional() -> void:
	var calls: Array[String] = []
	var model := _typed_model(1)
	model["wallet"] = {"gold": 1280, "cogs": 36}
	var root := PackPopup.build(model, true, Widgets.new(), {
		"unequip": Callable(), "equip": Callable(),
		"transfer_stash": func(_id: String, _deposit: bool): pass,
		"open_pack_skills": func(): calls.append("skills")})["root"] as Control
	add_child_autofree(root)
	var button := root.find_child("PackSkills", true, false) as Button
	assert_not_null(button)
	var header := root.find_child("InventoryHeader", true, false)
	var ordered_names := header.get_children().map(func(child: Node) -> String: return String(child.name))
	assert_eq(ordered_names.slice(ordered_names.find("BagTab")), [
		"BagTab", "StashTab", "PackSkills", "Currency_Gold", "Currency_Cogs", "PackClose"
	], "Navigation tabs stay together before currency and the trailing Close button.")
	button.pressed.emit()
	assert_eq(calls, ["skills"])
	var without_action := PackPopup.build(model, true, Widgets.new(), {})["root"] as Control
	add_child_autofree(without_action)
	assert_null(without_action.find_child("PackSkills", true, false))


func test_pack_tab_seam_rejects_stash_when_not_available() -> void:
	var menu := _popup(_typed_model(2, 1), [])["root"] as Control
	var battle := _popup(_typed_model(2, 1, "RUNNING"), [])["root"] as Control
	assert_true(PackPopup.select_tab(menu, &"pack"))
	assert_true(PackPopup.select_tab(menu, &"stash"))
	assert_false(PackPopup.select_tab(battle, &"stash"))
	assert_false(PackPopup.select_tab(menu, &"skills"))


func test_item_card_focus_is_read_only_activation_pins_and_repeat_closes() -> void:
	var calls: Array[String] = []
	var model := _typed_model(2)
	var built := PackPopup.build(model, true, Widgets.new(), {
		"inspect_item": func(id: String):
			calls.append("inspect:" + id),
		"equip": func(id: String): calls.append("equip:" + id)})
	var root := built["root"] as Control
	add_child_autofree(root)
	var cell := root.find_child("Item_item_1", true, false) as Button
	cell.focus_entered.emit()
	var card := root.find_child("ItemCard", true, false) as Control
	assert_false(card.visible, "Keyboard focus previews read-only data without displacing equipment.")
	assert_eq(root.get_meta("pack_view").card_id, "item_1")
	assert_false(bool(root.get_meta("pack_view").card_pinned), "Programmatic focus never pins.")
	assert_eq(calls, [], "Focus is a read-only comparison and does not request an action quote.")
	var actions := root.find_child("ItemActions", true, false) as Control
	assert_false(actions.visible, "Hover and focus keep commands hidden until activation.")
	cell.pressed.emit()
	assert_true(bool(root.get_meta("pack_view").card_pinned))
	assert_true(card.visible, "Activation opens the same inspector.")
	assert_eq(calls, ["inspect:item_1"], "A deliberate click refreshes its exact inspection.")
	assert_false(actions.visible, "The direct test callback records inspection; application actions stay wired by the composition callback.")
	cell.pressed.emit()
	assert_false(card.visible, "Repeating the selected cell closes the pinned card.")
	assert_true(PackPopup.cancel_item_card(root) == false, "Escape cancellation is idempotent after close.")


func test_short_comparison_keeps_both_roll_values_visible_at_720() -> void:
	var viewport := SubViewport.new()
	viewport.size = Vector2i(1280, 720)
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child_autofree(viewport)
	var selected := {"item_instance_id": "item_1", "template_id": "w1_starter_wand", "slot_id": "weapon",
		"tier": 1, "quality_id": "silver", "weapon_family": "wand",
		"main_rolls": [{"stat_id": "physical_atk", "kind": "flat", "value": 39, "affix_id": ""}]}
	var equipped := {"item_instance_id": "item_2", "template_id": "w1_starter_sword", "slot_id": "weapon",
		"tier": 1, "quality_id": "bronze", "weapon_family": "sword",
		"main_rolls": [{"stat_id": "physical_atk", "kind": "flat", "value": 20, "affix_id": ""}]}
	var model := _typed_model(1)
	model["inventory"] = [selected]
	model["equipment"] = {"weapon": equipped}
	var build := PackPopup.build(model, true, Widgets.new(), {"equip": func(_id: String): pass,
		"unequip": func(_slot: StringName): pass})
	var root: Control = build["root"]
	viewport.add_child(root)
	root.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	root.size = Vector2(viewport.size)
	build["inspect"].call({"selected": selected, "equipped": equipped})
	(root.find_child("Item_item_1", true, false) as Button).pressed.emit()
	await wait_process_frames(3)
	var scroll := root.find_child("ItemComparisonScroll", true, false) as ScrollContainer
	var row := (root.find_child("ItemChangeRows", true, false) as Control).get_child(0) as Control
	var values := row.get_node("StatEquipped") as Control
	assert_true(root.get_viewport_rect().encloses((root.find_child("ItemCard", true, false) as Control).get_global_rect()))
	assert_gte(scroll.size.y, 144.0, "The comparison leaves room for short roll values on the first screen.")
	assert_lte(values.get_global_rect().end.y, scroll.get_global_rect().end.y,
		"Selected and equipped values are visible without scrolling for a one-row comparison.")
	assert_eq((values as Label).text, "+20")
	assert_eq((row.get_node("StatSelected") as Label).text, "+39",
		"The first stat remains visible as worn → candidate without scrolling.")
	assert_lte((row.get_node("StatSelected") as Control).get_global_rect().end.y, scroll.get_global_rect().end.y)


func test_item_card_flips_and_clamps_near_viewport_edges() -> void:
	var calls: Array[String] = []
	var built := await _in_viewport(Vector2i(1280, 720), _typed_model(50), calls)
	var root := built["root"] as Control
	var view: PackPopup.View = root.get_meta("pack_view")
	var cell := root.find_child("Item_item_50", true, false) as Control
	view.activate_item("item_50")
	await wait_process_frames(2)
	var card := root.find_child("ItemCard", true, false) as Control
	assert_true(root.get_viewport_rect().encloses(card.get_global_rect().grow(-1.0)), "The card remains clamped inside the viewport.")
	assert_eq(calls, [])


func test_stash_tab_filters_sort_and_wallet_keep_instance_identity() -> void:
	var model := _typed_model(3, 2)
	model["inventory"][0]["template_id"] = "w1_starter_wand"
	model["inventory"][0]["slot_id"] = "weapon"
	model["inventory"][1]["template_id"] = "w1_starter_sword"
	model["inventory"][1]["slot_id"] = "weapon"
	model["inventory"][2]["template_id"] = "w1_starter_wand"
	model["inventory"][2]["slot_id"] = "helmet"
	model["stash"][0]["template_id"] = "w1_starter_wand"
	model["stash"][0]["slot_id"] = "weapon"
	model["stash"][1]["template_id"] = "w1_starter_sword"
	model["stash"][1]["slot_id"] = "helmet"
	model["wallet"] = {"gold": 1280, "cogs": 36}
	var root := PackPopup.build(model, true, Widgets.new(), {"transfer_stash": func(_id: String, _deposit: bool): pass})["root"] as Control
	add_child_autofree(root)
	assert_false((root.find_child("ItemCard", true, false) as Control).visible)
	assert_eq(((root.find_child("Currency_Gold", true, false) as Control).get_child(1) as Label).text, "1280")
	var stash_tab := root.find_child("StashTab", true, false) as Button
	stash_tab.pressed.emit()
	assert_true((root.find_child("StashSection", true, false) as Control).visible)
	assert_false((root.find_child("PackScroll", true, false) as Control).is_visible_in_tree())
	var stash_weapon := root.find_child("StashItem_item_100", true, false) as Button
	var stash_wearable := root.find_child("StashItem_item_101", true, false) as Button
	var stash_grid := root.find_child("StashGrid", true, false) as GridContainer
	var stash_backdrop: PackPopup.SlotBackdrop = root.get_meta("pack_view").backdrops[1]
	var stash_sort := root.find_child("StashSort", true, false) as Button
	assert_eq(stash_grid.get_meta("slots"), V101ProfileItems.SHARED_STASH_CAPACITY)
	assert_eq(stash_backdrop.grid_columns, PackPopup.STASH_COLUMNS)
	assert_eq(stash_backdrop._slot_rect(5).position.x, 5.0 * (stash_backdrop.extent + stash_backdrop.gap))
	assert_eq(stash_backdrop._slot_rect(6).position, Vector2(0.0, stash_backdrop.extent + stash_backdrop.gap),
		"Shared Stash backdrop follows its six-column grid.")
	assert_not_null(root.find_child("StashFilter_all", true, false))
	assert_not_null(root.find_child("StashFilter_weapons", true, false))
	assert_not_null(root.find_child("StashFilter_wearables", true, false))
	assert_not_null(stash_sort)
	stash_tab.grab_focus()
	stash_tab.gui_input.emit(_tab())
	assert_same(get_viewport().gui_get_focus_owner(), root.find_child("StashFilter_all", true, false),
		"Tab reaches the active Stash filter controls.")
	(root.find_child("StashFilter_weapons", true, false) as Button).pressed.emit()
	assert_false(stash_weapon.disabled)
	assert_true(stash_wearable.disabled)
	(root.find_child("StashFilter_all", true, false) as Button).pressed.emit()
	var original_stash_cell := stash_wearable
	stash_sort.pressed.emit()
	assert_same(root.find_child("StashItem_item_101", true, false), original_stash_cell,
		"Sort reorders the existing identity-bound Stash cell.")
	assert_eq(String((stash_grid.get_child(0) as Control).get_meta("item_id")), "item_101",
		"Stable Stash sort uses slot, template, then instance ID.")
	(root.find_child("BagTab", true, false) as Button).pressed.emit()
	var view: PackPopup.View = root.get_meta("pack_view")
	view.set_filter(1)
	assert_false((root.find_child("Item_item_1", true, false) as Control).is_disabled(), "Weapons remain selectable.")
	assert_true((root.find_child("Item_item_3", true, false) as Control).is_disabled(), "Wearables are dimmed without shifting their slots.")
	view.set_filter(0)
	view.sort_pack()
	assert_eq(view.pack_layout.slots[0], "item_3", "Stable sort orders by slot, template, then instance ID.")
	assert_eq(String((view.pack_grid.get_child(0) as Control).get_meta("item_id", "")), "item_3")
	assert_eq(String((view.cells["item_3"] as Control).get_meta("item_id")), "item_3")
	for index: int in view.pack_grid.get_child_count():
		var cell := view.pack_grid.get_child(index) as PackPopup.CellButton
		assert_eq(cell.slot_index, index, "Every Pack cell, including empty drop cells, is rebound after sort.")
		assert_eq(cell.get_index(), index)
		if cell.has_meta("item_id"):
			assert_eq(view.pack_layout.slots[index], String(cell.get_meta("item_id")))
		else:
			assert_eq(view.pack_layout.slots[index], "")


func test_outside_pointer_routing_ignores_wheel_and_confirmation() -> void:
	var viewport := SubViewport.new()
	viewport.size = Vector2i(1280, 720)
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child_autofree(viewport)
	var model := _typed_model(1, 1)
	model["salvage_confirmation"] = {"item_id": "item_1", "template_id": "w1_starter_sword",
		"quality_id": "bronze", "gold": 10, "cogs": 1, "action_id": 8}
	var calls: Array[String] = []
	var build := PackPopup.build(model, true, Widgets.new(), {
		"equip": func(_id: String): pass,
		"unequip": func(_slot: StringName): pass,
		"transfer_stash": func(_id: String, _deposit: bool): pass,
		"request_pack_salvage": func(_quote: Dictionary, _rect: Rect2): pass,
		"confirm_pack_salvage": func(_token: int): calls.append("confirm"),
		"cancel_pack_salvage": func(_token: int): calls.append("cancel")})
	var root: Control = build["root"]
	viewport.add_child(root)
	root.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	root.size = Vector2(viewport.size)
	var view: PackPopup.View = root.get_meta("pack_view")
	view.activate_item("item_1")
	await wait_process_frames(2)
	var card := root.find_child("ItemCard", true, false) as Control
	assert_true(card.visible)
	assert_not_null(root.find_child("PackSalvageConfirmation", true, false))
	var bag_tab := root.find_child("BagTab", true, false) as Button
	var point := bag_tab.get_global_rect().get_center()
	var wheel := InputEventMouseButton.new()
	wheel.position = point
	wheel.global_position = point
	wheel.button_index = MOUSE_BUTTON_WHEEL_DOWN
	wheel.pressed = true
	viewport.push_input(wheel, true)
	await wait_process_frames(1)
	assert_true(card.visible, "Wheel events do not dismiss the card or confirmation.")
	for pressed: bool in [true, false]:
		var click := InputEventMouseButton.new()
		click.position = point
		click.global_position = point
		click.button_index = MOUSE_BUTTON_LEFT
		click.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed else 0
		click.pressed = pressed
		viewport.push_input(click, true)
		await wait_process_frames(1)
	assert_true(card.visible, "A consuming tab click cannot abandon a live confirmation token.")
	assert_not_null(root.find_child("PackSalvageConfirmation", true, false))
	assert_eq(calls, [])
	var plain := PackPopup.build(_typed_model(1, 1), true, Widgets.new(), {
		"equip": func(_id: String): pass, "unequip": func(_slot: StringName): pass,
		"transfer_stash": func(_id: String, _deposit: bool): pass})["root"] as Control
	viewport.add_child(plain)
	plain.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	plain.size = Vector2(viewport.size)
	var plain_view: PackPopup.View = plain.get_meta("pack_view")
	plain_view.activate_item("item_1")
	var plain_card := plain.find_child("ItemCard", true, false) as Control
	var consuming_control := Button.new()
	consuming_control.name = "OutsideConsumingControl"
	consuming_control.position = Vector2(1100.0, 640.0)
	consuming_control.size = Vector2(100.0, 40.0)
	plain.add_child(consuming_control)
	var plain_point := consuming_control.get_global_rect().get_center()
	var outside_click := InputEventMouseButton.new()
	outside_click.position = plain_point
	outside_click.global_position = plain_point
	outside_click.button_index = MOUSE_BUTTON_LEFT
	outside_click.button_mask = MOUSE_BUTTON_MASK_LEFT
	outside_click.pressed = true
	viewport.push_input(outside_click)
	await wait_process_frames(1)
	assert_false(plain_card.visible, "A left click on a consuming control outside the card dismisses it.")


func test_pinned_item_card_restores_exact_id_across_popup_rebuild() -> void:
	var calls: Array[String] = []
	var old := _popup(_typed_model(2), calls)
	var old_root := old["root"] as Control
	var old_view: PackPopup.View = old_root.get_meta("pack_view")
	old_view.focus_item("item_2")
	old_view.activate_item("item_2")
	assert_true(old_view.card_pinned)
	var anchor := PackPopup.focus_anchor(old_root)
	assert_eq(anchor["pinned_id"], "item_2")
	var replacement := _popup(_typed_model(2), calls)
	var root := replacement["root"] as Control
	PackPopup.set_focus_anchor(root, anchor)
	var view: PackPopup.View = root.get_meta("pack_view")
	assert_true(view.card_pinned)
	assert_eq(view.card_id, "item_2")
	assert_true((root.find_child("ItemCard", true, false) as Control).visible)
	assert_eq(PackPopup.selection(root)["selected"]["item_instance_id"], "item_2")


func test_pinned_details_dock_without_covering_pack() -> void:
	for dims: Vector2i in [Vector2i(1920, 1080), Vector2i(1280, 720)]:
		var calls: Array[String] = []
		var built := await _in_viewport(dims, _typed_model(50, 24), calls)
		var root := built.root as Control
		root.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
		root.size = Vector2(dims)
		var view: PackPopup.View = root.get_meta("pack_view")
		for tab: StringName in [&"pack", &"stash"]:
			view.set_tab(tab, false)
			var stash := tab == &"stash"
			var id := "item_101" if stash else "item_2"
			var grid := (view.grids[1] if stash else view.pack_grid) as GridContainer
			var entry := view.cells[id] as Button
			var first_cell := grid.get_child(0)
			entry.grab_focus()
			view.activate_item(id)
			await wait_process_frames(4)
			var card := view.item_card.get_global_rect()
			var visible_grid := grid.get_global_rect().intersection(
				(view.stash_scroll if stash else view.pack_scroll).get_global_rect())
			assert_true(view.panel.get_global_rect().grow(1).encloses(card), "Inspector inside modal, %s, %s" % [dims, tab])
			assert_false(card.intersects(view.close_button.get_global_rect()), "Close remains reachable.")
			assert_false(card.intersects((root.find_child("InventoryHeader", true, false) as Control).get_global_rect()))
			if grid.is_visible_in_tree():
				assert_false(card.intersects(visible_grid), "Pinned inspector never covers visible cells.")
			assert_true(view.geometry.has("inspector_width"))
			assert_true(view.geometry.has("inspector_docked"))
			assert_eq(view.geometry.get("inspector_docked"), dims.x == 1920)
			var back := root.find_child("CloseItemCard", true, false) as Button
			assert_true(back.is_visible_in_tree())
			assert_gte(back.size.y, 48.0)
			if dims.x == 1920:
				assert_almost_eq(card.size.x, 600.0, 1.0)
				assert_gte(view.equipment_column.size.x, 190.0)
				assert_true(view.equipment_column.is_visible_in_tree())
				assert_false(card.intersects(view.equipment_column.get_global_rect()))
			else:
				assert_false(view.pack_column.is_visible_in_tree(), "A dedicated detail page replaces the bag, never an overlay.")
				assert_same(root.get_viewport().gui_get_focus_owner(), back)
			assert_eq(grid.get_child_count(), 24 if stash else 50)
			assert_gte(entry.size.x, 48.0)
			for long_title: String in ["Storm-forged wand of the forgotten northern watch",
					"Quyền trượng của người canh gác thành trì phương Bắc lãng quên"]:
				var header := view.selected_header
				header.configure(long_title, 0, "SELECTED", long_title, "Silver", Color.WHITE, [])
				await wait_process_frames(3)
				assert_eq(header.title_px, VoidTokens.FONT_ITEM_NAME)
				assert_eq(header.caption_px, VoidTokens.FONT_UI_CAPTION)
				assert_gte(header._caption_height(), header.get_theme_font(&"font", &"Label").get_height(header.caption_px))
				assert_gte(view.selected_rolls.row_px, VoidTokens.FONT_UI_BODY)
				assert_gte(view.equipped_rolls.row_px, VoidTokens.FONT_UI_BODY)
				assert_gte(header.size.y + 1.0, header.header_height())
				assert_true(view.panel.get_global_rect().grow(1).encloses(view.item_card.get_global_rect()))
				assert_false(view.compare_scroll.get_global_rect().intersects(view.action_row.get_global_rect()))
				assert_true(view.item_card.get_global_rect().grow(1).encloses(view.action_row.get_global_rect()))
			back.pressed.emit()
			await wait_process_frames(2)
			assert_false(view.item_card.visible)
			assert_true(grid.is_visible_in_tree())
			assert_same(grid.get_child(0), first_cell, "No recreation on pin/back.")
			assert_same(root.get_viewport().gui_get_focus_owner(), entry)


func test_unpinned_hover_preserves_equipment_pointer_targets() -> void:
	for dims: Vector2i in [Vector2i(1920, 1080), Vector2i(1280, 720)]:
		var model := _typed_model(2)
		model["equipment"] = {"weapon": _typed_items(1, 90)[0]}
		var calls: Array[String] = []
		var built := await _in_viewport(dims, model, calls)
		var root := built.root as Control
		var viewport := built.viewport as SubViewport
		var view: PackPopup.View = root.get_meta("pack_view")
		var cell := view.cells["item_2"] as Control
		var socket := root.find_child("Slot_weapon", true, false) as Button
		var socket_rect := socket.get_global_rect()
		var portrait_rect := view.outfit_preview.get_global_rect()
		await _pointer_at(viewport, cell.get_global_rect().get_center())
		assert_false(view.card_pinned)
		assert_eq(calls, [])
		assert_true(view.equipment_column.is_visible_in_tree(), "Hover must not remove equipment controls.")
		assert_eq(socket.get_global_rect(), socket_rect, "Original socket pointer target must remain stable.")
		assert_eq(view.outfit_preview.get_global_rect(), portrait_rect)
		if view.item_card.visible:
			assert_false(view.item_card.get_global_rect().intersects(socket_rect))
			assert_false(view.item_card.get_global_rect().intersects(portrait_rect))
		for button: Button in view.slot_buttons:
			assert_true(button.is_visible_in_tree())
		await _pointer_at(viewport, socket_rect.get_center())
		await _press_at(viewport, socket_rect.get_center(), true)
		await _press_at(viewport, socket_rect.get_center(), false)
		assert_true(view.card_pinned, "One real pointer click must still select the equipped item.")
		assert_eq(view.card_id, "item_90")


func test_pinned_decision_caption_and_body_use_scoped_roles() -> void:
	var calls: Array[String] = []
	var model := _typed_model(2)
	model["equipment"] = {"weapon": _typed_items(1, 90)[0]}
	var root := _popup(model, calls, {"detail_for": func(id: String) -> Dictionary:
		return _detail(id, model.equipment.weapon)})["root"] as Control
	var view: PackPopup.View = root.get_meta("pack_view")
	view.activate_item("item_2")
	await wait_process_frames(3)
	for header: PackPopup.RollColumn in [view.selected_header, view.equipped_header]:
		var has_role: bool = header.get_property_list().any(func(p: Dictionary) -> bool: return p.name == "caption_px")
		assert_true(has_role, "The custom drawn caption has an explicit inspectable font role.")
		if has_role:
			assert_eq(header.get("caption_px"), VoidTokens.FONT_UI_CAPTION)
			assert_eq(header.icon_node.position.y, header._caption_height())
	assert_gte(view.compare_caption.get_theme_font_size(&"font_size"), VoidTokens.FONT_UI_CAPTION)
	for label: Label in [view.family_hint, view.action_hint, view.gear_summary, view.move_hint, view.passive_hint]:
		assert_gte(label.get_theme_font_size(&"font_size"), VoidTokens.FONT_UI_BODY)


func test_docked_bag_icon_keeps_readable_square_and_corner_marks() -> void:
	var viewport := SubViewport.new()
	viewport.size = Vector2i(1920, 1080)
	add_child_autofree(viewport)
	var model := _typed_model(50)
	var worn: Dictionary = _detail("item_90")["selected"]
	worn.main_rolls[0].value = 1
	model["equipment"] = {"weapon": worn}
	var built := PackPopup.build(model, true, Widgets.new(), {
		"equip": func(_id: String): pass,
		"unequip": func(_slot: StringName): pass,
		"compare_rows": func(_ids: Array) -> Dictionary: return {"item_2": _detail("item_2", worn)}
	}, "item_2")
	var root := built.root as Control
	viewport.add_child(root)
	var view: PackPopup.View = root.get_meta("pack_view")
	await wait_process_frames(3)
	view.activate_item("item_2")
	await wait_process_frames(4)
	var cell := view.cells["item_2"] as PackPopup.CellButton
	var icon := cell.icon_node
	assert_gte(cell.size.x, 48.0)
	assert_gte(icon.size.x, 40.0)
	assert_eq(icon.size.x, icon.size.y)
	assert_true(cell.get_global_rect().grow(-3.0).encloses(icon.get_global_rect()))
	var badge := cell.find_child("NewLoot_item_2", true, false) as Label
	var cue := cell.find_child("Upgrade_item_2", true, false) as PackPopup.UpgradeCue
	assert_not_null(badge)
	assert_not_null(cue)
	if badge != null:
		assert_false(badge.get_global_rect().intersects(icon.get_global_rect()), "NEW label remains above icon.")
	if cue != null:
		assert_gt(cue.compact_edge, 0.0)
		assert_lte(cue.position.x + cue.position.y + cue.compact_edge, 2.0 * icon.position.x,
			"Compact triangular cue stays outside icon's top-left corner.")
	# The explicit minimum cell is independently exercised; resize must not retain stale offsets.
	cell.place(48.0)
	cell.size = Vector2(48.0, 48.0)
	assert_eq(icon.size, Vector2(40.0, 40.0))
	assert_true(cell.get_global_rect().grow(-3.0).encloses(icon.get_global_rect()))


func test_click_plan_does_not_toggle_exact_visible_pinned_action() -> void:
	var plan := preload("res://tests/support/pack_popup_plan.gd")
	var built := await _in_viewport(Vector2i(1920, 1080), _typed_model(2), [])
	var root := built.root as Control
	var view: PackPopup.View = root.get_meta("pack_view")
	var host := built.viewport as SubViewport
	assert_eq(plan.click_plan(host, "Equip_item_2"), ["Item_item_2", "Equip_item_2"])
	view.activate_item("item_2")
	await wait_process_frames(3)
	assert_true(view.card_pinned)
	var action := root.find_child("Equip_item_2", true, false) as Button
	assert_not_null(action)
	if action == null:
		return
	assert_true(action.is_visible_in_tree())
	assert_false(action.disabled)
	assert_eq(plan.click_plan(host, "Equip_item_2"), ["Equip_item_2"])
	assert_eq(plan.click_plan(host, "Equip_item_1"), ["Item_item_1", "Equip_item_1"])
	action.disabled = true
	assert_eq(plan.click_plan(host, "Equip_item_2"), ["Item_item_2", "Equip_item_2"])
	view.activate_item("item_2")
	assert_false(view.card_pinned, "Real repeated cell activation still toggles the inspector closed.")


func test_upgrade_and_lock_states_not_color_only() -> void:
	var previous := TranslationServer.get_locale()
	for locale: int in [0, 1]:
		preload("res://game/presentation/ui/shared/vietnamese.gd").apply(locale)
		var model := _typed_model(50)
		var worn: Dictionary = _detail("item_92").selected
		worn.main_rolls[0].value = 20
		model.equipment = {"weapon": worn}
		var better := _detail("item_50", worn)
		better.selected.locked = true
		var tie := _detail("item_48", worn)
		tie.selected.main_rolls[0].value = 20
		var off_family := _detail("item_49", worn)
		var fixture := {"item_50": better, "item_48": tie, "item_49": off_family}
		var built := PackPopup.build(model, true, Widgets.new(), {
			"equip": func(_id: String): pass, "unequip": func(_slot: StringName): pass,
			"compare_rows": func(_ids: Array) -> Dictionary: return fixture
		}, "item_50")
		var viewport := SubViewport.new()
		viewport.size = Vector2i(1920, 1080)
		add_child_autofree(viewport)
		var root := built.root as Control
		viewport.add_child(root)
		var view: PackPopup.View = root.get_meta("pack_view")
		await wait_process_frames(3)
		view.activate_item("item_50")
		await wait_process_frames(4)
		for id: String in fixture:
			var item := view.cells[id] as PackPopup.CellButton
			var cue := item.get_node_or_null("Upgrade_" + id) as Control
			assert_eq(cue != null and cue.is_visible_in_tree(),
				PackPopup.is_upgrade(fixture[id].selected, worn), id)
		var cell := view.cells["item_50"] as PackPopup.CellButton
		var unlocked := view.cells["item_48"] as PackPopup.CellButton
		var spoken := cell.accessibility_name + " " + cell.accessibility_description
		assert_string_contains(spoken, cell.tr("Locked"), "Protective lock is announced on the cell itself.")
		assert_false((unlocked.accessibility_name + " " + unlocked.accessibility_description).contains(cell.tr("Locked")))
		assert_true(spoken.contains(cell.tr("Upgrade: no stat lower than equipped.")) or
			spoken.contains(cell.tr("Upgrade: no stat lower than equipped")), "Localized strict upgrade cue.")
		assert_string_contains(spoken, cell.tr("New item."))
		var lock := cell.get_node_or_null("Lock_item_50") as TextureRect
		assert_not_null(lock)
		if lock != null:
			assert_true(lock.is_visible_in_tree())
			assert_same(lock.texture, Widgets.icon("lock"))
			assert_eq(lock.mouse_filter, Control.MOUSE_FILTER_IGNORE)
		assert_null(unlocked.get_node_or_null("Lock_item_48"))
		assert_eq(cell.slot_index, 49)
		var above := view.cells["item_40"] as PackPopup.CellButton
		var badge := cell.get_node("NewLoot_item_50") as Label
		assert_false(badge.get_global_rect().intersects(above.icon_node.get_global_rect()),
			"Real last row: the badge may overhang the gutter, never another item's art.")
		assert_false(badge.get_global_rect().intersects(cell.icon_node.get_global_rect()))
		assert_gte(cell.icon_node.size.x, 40.0)
	TranslationServer.set_locale(previous)


func test_pack_stat_chips_paint_localized_names_with_real_values() -> void:
	var strip := PackPopup.StatStrip.new()
	add_child_autofree(strip)
	strip.show_stats({"max_hp": 217, "physical_atk": 54, "magic_atk": 17, "physical_def": 26, "magic_def": 13})
	var previous := TranslationServer.get_locale()
	for locale: int in [0, 1]:
		preload("res://game/presentation/ui/shared/vietnamese.gd").apply(locale)
		# Exercise the paint input, not a tooltip or a second accessibility-only copy.
		assert_true(strip.has_method("chip_caption"), "One custom-painted strip exposes its actual chip captions.")
		if strip.has_method("chip_caption"):
			for index: int in PackPopup.STAT_MARKS.size():
				assert_eq(strip.call("chip_caption", index), strip.tr(PackPopup.STAT_MARKS[index][1]))
		assert_eq(strip.values, [["max_hp", 217], ["physical_atk", 54], ["magic_atk", 17],
			["physical_def", 26], ["magic_def", 13]])
	TranslationServer.set_locale(previous)


func test_intermediate_docked_new_marker_keeps_both_rows_art_clear() -> void:
	var old_locale := TranslationServer.get_locale()
	for locale: int in [0, 1]:
		preload("res://game/presentation/ui/shared/vietnamese.gd").apply(locale)
		for dims: Vector2i in [Vector2i(1840, 1035), Vector2i(1824, 1026)]:
			var model := _typed_model(50)
			var worn: Dictionary = _detail("item_92").selected
			worn.main_rolls[0].value = 20
			model.equipment = {"weapon": worn}
			var better := _detail("item_50", worn)
			better.selected.locked = true
			var built := PackPopup.build(model, true, Widgets.new(), {
				"equip": func(_id: String): pass, "unequip": func(_slot: StringName): pass,
				"compare_rows": func(_ids: Array) -> Dictionary: return {"item_50": better}
			}, "item_50")
			var viewport := SubViewport.new()
			viewport.size = dims
			add_child_autofree(viewport)
			viewport.add_child(built.root)
			var view: PackPopup.View = built.root.get_meta("pack_view")
			await wait_process_frames(3)
			view.activate_item("item_50")
			await wait_process_frames(4)
			var cell := view.cells["item_50"] as PackPopup.CellButton
			assert_eq(cell.slot_index, 49)
			assert_gte(cell.icon_node.size.x, 40.0)
			var above := view.cells["item_40"] as PackPopup.CellButton
			var badge := cell.get_node_or_null("NewLoot_item_50") as Control
			var compact := cell.get_node_or_null("NewLootCompact_item_50") as Control
			var visible_marker: Control = badge if badge != null and badge.is_visible_in_tree() else compact
			assert_not_null(visible_marker)
			if visible_marker != null:
				assert_true(visible_marker.is_visible_in_tree())
				assert_false(visible_marker.get_global_rect().intersects(above.icon_node.get_global_rect()), str(dims))
				assert_false(visible_marker.get_global_rect().intersects(cell.icon_node.get_global_rect()), str(dims))
				assert_eq(visible_marker.mouse_filter, Control.MOUSE_FILTER_IGNORE)
				if visible_marker == compact:
					assert_string_contains(compact.accessibility_name, compact.tr("New item."))
					assert_gte(compact.size.x, 10.0)
					assert_gte(compact.size.y, 10.0)
			assert_string_contains(cell.accessibility_description, cell.tr("New item."))
	TranslationServer.set_locale(old_locale)


func test_stat_chips_use_token_sizes_and_unclipped_paint_geometry() -> void:
	var old_locale := TranslationServer.get_locale()
	for locale: int in [0, 1]:
		preload("res://game/presentation/ui/shared/vietnamese.gd").apply(locale)
		for dims: Vector2i in [Vector2i(1920, 1080), Vector2i(1840, 1035), Vector2i(1824, 1026), Vector2i(1280, 720)]:
			var model := _typed_model(2)
			model.stats = {"max_hp": 1850, "physical_atk": 420, "magic_atk": 375, "physical_def": 113, "magic_def": 90}
			var built := await _in_viewport(dims, model, [])
			var strip := built.root.find_child("StatRow", true, false) as PackPopup.StatStrip
			assert_true(strip.has_method("chip_layout"), "The real draw-path geometry must expose its fixed token-role sizes.")
			if not strip.has_method("chip_layout"):
				continue
			var rects: Array[Rect2] = []
			for index: int in PackPopup.STAT_MARKS.size():
				var geometry: Dictionary = strip.call("chip_layout", index)
				assert_eq(geometry["value_px"], VoidTokens.FONT_STAT_VALUE)
				assert_gte(int(geometry["caption_px"]), VoidTokens.FONT_UI_CAPTION)
				var chip: Rect2 = geometry["chip_rect"]
				var glyph: Rect2 = geometry["glyph_rect"]
				var caption: Rect2 = geometry["caption_rect"]
				var value: Rect2 = geometry["value_rect"]
				assert_eq(glyph.size, Vector2(28, 28))
				assert_true(Rect2(Vector2.ZERO, strip.size).grow(0.1).encloses(chip), str(dims))
				for part: Rect2 in [glyph, caption, value]:
					assert_true(chip.grow(0.1).encloses(part), str(dims))
				assert_false(glyph.intersects(caption))
				assert_false(glyph.intersects(value))
				assert_false(caption.intersects(value))
				for prior: Rect2 in rects:
					assert_false(prior.intersects(chip))
				rects.append(chip)
				assert_eq(strip.call("_get_tooltip", chip.get_center()),
					"%s  ·  %d" % [Widgets.STAT_TITLES.get(strip.values[index][0], strip.values[index][0]), strip.values[index][1]])
	TranslationServer.set_locale(old_locale)
