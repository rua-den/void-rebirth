extends RefCounted
## Typed (V1.0.1 / W2) Pack and Shared Stash as one centred modal popup.
##
## Pack is a fixed 6 x 5 grid (exactly 30 cells, filled or empty) and the menu-only Shared
## Stash a fixed 6 x 4 grid (24 cells). Each filled cell is one focusable button whose
## 30 px logical icon sits inside a larger pointer/focus target. Selecting a cell shows the
## existing read-only same-slot comparison plus the actions for that exact item. The builder
## consumes committed data only; every command, confirmation and rule stays outside, in the
## `actions` the composition root passes in.
const Widgets = preload("res://game/presentation/ui/shared/ui_widgets.gd")
const GearIcon = preload("res://game/presentation/ui/inventory/gear_icon.gd")
const InventoryScreen = preload("res://game/presentation/screens/inventory/inventory_screen.gd")

const COLUMNS: int = 6
const PACK_ROWS: int = 5
const STASH_ROWS: int = 4
const PACK_CELLS: int = COLUMNS * PACK_ROWS
const STASH_CELLS: int = COLUMNS * STASH_ROWS
## Pointer and focus target; the 30 px logical icon (Widgets.PACK_ICON_EXTENT) sits inside it.
const CELL_EXTENT: float = 60.0
const CELL_GAP: int = 8
const GRID_WIDTH: float = COLUMNS * CELL_EXTENT + (COLUMNS - 1) * CELL_GAP
const DETAIL_WIDTH: float = 540.0
## Above the UI margin layer (z 400) and the W2 skill reference (z 399/401).
const POPUP_Z_INDEX: int = 450
const QUALITY_TINTS: Dictionary = {
	"bronze": Color("c98a4b"), "silver": Color("c3cad6"), "gold": Color("e6c27c")}


## Mutable selection state. A RefCounted owner keeps a lambda-free, single source of truth for
## the selected item; the popup root holds it in node meta "pack_view" for its lifetime.
class View extends RefCounted:
	var widgets: Widgets
	var actions: Dictionary
	var inspect: Callable
	var can_act: bool = false
	var live: bool = false
	var queued_id: String = ""
	var show_stash: bool = false
	var stash_full: bool = false
	var pack_full: bool = false
	var lock_hint: String = ""
	var equipment: Dictionary = {}
	var packed: Dictionary = {}
	var stashed: Dictionary = {}
	var cells: Dictionary = {}
	var selected_id: String = ""
	var prompt: Label
	var columns: HBoxContainer
	var selected_rolls: Label
	var equipped_rolls: Label
	var action_row: HBoxContainer
	var action_box: HBoxContainer
	var salvage_button: Button
	var salvage_quote: Dictionary = {}
	var close_button: Button
	var slot_list: Control

	## User gesture (click, Enter or focus). Same-item repeats are ignored, so the
	## focus + press of one pointer click asks the read-only inspection once.
	func select(id: String) -> void:
		if id.is_empty() or id == selected_id:
			return
		if inspect.is_valid():
			inspect.call(id)
		else:
			_apply_selection(id)

	## Detached read-only detail from the composition root; empty clears the selection.
	func present(detail: Dictionary) -> void:
		if salvage_button != null:
			salvage_quote = detail.get("salvage_quote", {})
			var guarded := bool(salvage_quote.get("keep_weapon", false))
			salvage_button.visible = not salvage_quote.is_empty()
			salvage_button.text = "KEEP LAST WEAPON" if guarded else "SALVAGE"
			salvage_button.tooltip_text = "Keep a weapon that a Base character can equip." if guarded else ""
			Widgets.set_disabled(salvage_button, guarded)
		prompt.visible = detail.is_empty()
		columns.visible = not detail.is_empty()
		if detail.is_empty():
			_apply_selection("")
			return
		var left: Dictionary = detail["selected"]
		var right: Dictionary = detail.get("equipped", {})
		selected_rolls.text = View._roll_text("SELECTED", left)
		equipped_rolls.text = ("ALREADY EQUIPPED"
			if left["item_instance_id"] == right.get("item_instance_id", "")
			else View._roll_text("EQUIPPED", right))
		_apply_selection(String(left["item_instance_id"]))

	func _apply_selection(id: String) -> void:
		if cells.has(selected_id):
			View._style_cell(cells[selected_id], false)
		selected_id = id
		if cells.has(id):
			View._style_cell(cells[id], true)
		for child: Node in action_box.get_children():
			action_box.remove_child(child)
			child.queue_free()
		if packed.has(id):
			_add_pack_actions(id, packed[id])
		elif stashed.has(id) and show_stash:
			_add_withdraw(id)
		action_box.visible = action_box.get_child_count() > 0
		action_row.visible = action_box.visible or (salvage_button != null and salvage_button.visible)

	func _add_pack_actions(id: String, entry: Dictionary) -> void:
		var slot := String(entry.get("slot_id", ""))
		var replaces := equipment.has(slot)
		var is_live_weapon := live and replaces and slot == "weapon"
		var live_action := Callable()
		var capture: Callable = actions.get("capture_live_weapon_swap", Callable())
		# Built here, never at click time: the control owns the exact detached view it showed.
		if is_live_weapon and queued_id.is_empty() and capture.is_valid():
			live_action = capture.call(id)
		var equip: Callable = actions["equip"]
		var act := live_action if live_action.is_valid() else func(): equip.call(id)
		var queued := is_live_weapon and queued_id == id
		var button := widgets._button("QUEUED" if queued else ("SWAP" if replaces else "EQUIP"), act, true)
		button.name = "Equip_%s" % id
		var available := can_act or live_action.is_valid()
		var tip := "Replace equipped gear and return it to Pack." if replaces else "Equip in the empty slot."
		if is_live_weapon:
			tip = InventoryScreen.LIVE_SWAP_QUEUED if not queued_id.is_empty() else "Swap after the current action."
		button.tooltip_text = tip if available or (is_live_weapon and not queued_id.is_empty()) else lock_hint
		InventoryScreen.compact(button)
		Widgets.set_disabled(button, not can_act and not live_action.is_valid())
		_add_action(button)
		var transfer: Callable = actions.get("transfer_stash", Callable())
		if show_stash and transfer.is_valid():
			var store := View._stash_button(widgets, transfer, id, true, can_act and not stash_full)
			if stash_full:
				store.tooltip_text = "Shared Stash is full."
			_add_action(store)

	func _add_withdraw(id: String) -> void:
		var transfer: Callable = actions.get("transfer_stash", Callable())
		if not transfer.is_valid():
			return
		var take := View._stash_button(widgets, transfer, id, false, can_act and not pack_full)
		if pack_full:
			take.tooltip_text = "Pack is full."
		_add_action(take)

	func _add_action(button: Button) -> void:
		button.gui_input.connect(zone_input.bind(button))
		action_box.add_child(button)

	## Tab and Shift+Tab move between zones (Pack grid, Stash grid, item actions), never cell by
	## cell: arrows walk a grid, so a 54-cell popup does not cost 54 key presses to reach an action.
	func zone_input(event: InputEvent, source: Control) -> void:
		# Shift+Tab also matches the shift-less "next" action, so test "previous" first.
		var backward := event.is_action_pressed(&"ui_focus_prev")
		var forward := not backward and event.is_action_pressed(&"ui_focus_next")
		if not forward and not backward:
			return
		var zone := _zone_of(source)
		var step := 1 if forward else -1
		var target: Control = null
		var index := zone + step
		while target == null and index >= 0 and index <= 2:
			target = _zone_entry(index)
			index += step
		if target == null:
			if zone == 2 and forward:
				return  # The equipment buttons follow in tree order.
			target = _exit_target() if forward else close_button
		if target != null:
			target.grab_focus()
			source.accept_event()

	func _zone_of(source: Control) -> int:
		var id := String(source.get_meta("item_id", ""))
		if packed.has(id):
			return 0
		return 1 if stashed.has(id) else 2

	func _zone_entry(zone: int) -> Control:
		if zone < 2:
			var wanted: Dictionary = packed if zone == 0 else stashed
			if wanted.has(selected_id) and cells.has(selected_id):
				return cells[selected_id]
			for id: String in wanted:
				if cells.has(id):
					return cells[id]
			return null
		for child: Node in action_box.get_children():
			if (child as Button).focus_mode != Control.FOCUS_NONE:
				return child as Control
		if salvage_button != null and salvage_button.visible and salvage_button.focus_mode != Control.FOCUS_NONE:
			return salvage_button
		return null

	func _exit_target() -> Control:
		for node: Node in slot_list.find_children("*", "Button", true, false):
			if (node as Button).focus_mode != Control.FOCUS_NONE:
				return node as Control
		return close_button

	func _on_salvage_pressed() -> void:
		var request: Callable = actions.get("request_pack_salvage", Callable())
		if request.is_valid() and not salvage_quote.is_empty():
			request.call(salvage_quote.duplicate(), salvage_button.get_global_rect())


	static func _stash_button(widgets: Widgets, action: Callable, id: String, deposit: bool,
			enabled: bool) -> Button:
		var button := widgets._button("STORE" if deposit else "TAKE", func(): action.call(id, deposit))
		button.name = ("Deposit_" if deposit else "Withdraw_") + id
		button.tooltip_text = "Move to Shared Stash." if deposit else "Move to Pack."
		InventoryScreen.compact(button)
		Widgets.set_disabled(button, not enabled)
		return button

	static func _typed_name(id: StringName) -> String:
		var family := GearIcon.reward_trial_family(id)
		return String(family).capitalize() if family != &"" else Widgets.humanize(String(id).trim_prefix("w1_"))

	static func _typed_look(row: Dictionary, slot: String) -> GearDisplay.Entry:
		var id := StringName(row.get("template_id", ""))
		var look := GearDisplay.describe(id, StringName(slot))
		if not row.is_empty():
			look.display_name = View._typed_name(id)
			look.tier = int(row.get("tier", 0))
			look.description = String(row.get("quality_id", "")).capitalize()
			look.known = true
		return look

	static func _roll_text(caption: String, row: Dictionary) -> String:
		if row.is_empty():
			return caption + "\nEmpty slot"
		var slot := String(row["slot_id"])
		var look := View._typed_look(row, slot)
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

	static func _style_cell(cell: Button, selected: bool) -> void:
		var tint: Color = cell.get_meta("tint")
		var normal := View._cell_box(Color("17202b"), tint.darkened(0.2), 2)
		var hover := View._cell_box(Color("212b38"), tint, 2)
		var chosen := View._cell_box(Color("2a3342"), VoidTokens.GOLD_BRIGHT, 4)
		cell.add_theme_stylebox_override("normal", chosen if selected else normal)
		cell.add_theme_stylebox_override("hover", chosen if selected else hover)
		cell.add_theme_stylebox_override("pressed", chosen)
		cell.add_theme_stylebox_override("hover_pressed", chosen)
		var focus := View._cell_box(Color.TRANSPARENT, VoidTokens.INK, 3)
		focus.draw_center = false
		cell.add_theme_stylebox_override("focus", focus)

	static func _cell_box(fill: Color, edge: Color, width: int) -> StyleBoxFlat:
		var box := StyleBoxFlat.new()
		box.bg_color = fill
		box.border_color = edge
		box.set_border_width_all(width)
		box.set_corner_radius_all(VoidTokens.RADIUS_CONTROL)
		return box


## Returns {"root": modal Control to mount over the whole screen, "panel": PackAndEquipment,
## "scroll": equipment slot scroll, "loadout_feedback": Label, "inspect": Callable(detail)}.
static func build(model: Dictionary, profile_ready: bool, widgets: Widgets, actions: Dictionary,
		new_pack_item: String = "") -> Dictionary:
	var state := String(model.get("app_state", ""))
	var failed := state == "FAILED"
	var can_act := profile_ready and not failed and bool(model.get("equipment_editable", true))
	var stash_action: Callable = actions.get("transfer_stash", Callable())
	var show_stash := state == "MENU" and stash_action.is_valid()
	var live := profile_ready and not failed and bool(model.get("live_weapon_enabled", false))
	var queued_id := String(model.get("live_weapon_pending_item", "")) if live else ""
	var inventory: Array = model.get("inventory", [])
	var stash: Array = model.get("stash", []) if show_stash else []
	var full := inventory.size() >= V101ProfileItems.PACK_CAPACITY
	var stash_full := stash.size() >= V101ProfileItems.SHARED_STASH_CAPACITY
	var warn_stash_at_header: bool = (show_stash and stash_full and not full
		and model.get("w2_reward_mode") == "approved_trial")
	var equipment: Dictionary = model.get("equipment", {})
	var lock_hint: String = (InventoryScreen.LOADOUT_LOCK_MESSAGE if state != "MENU"
		else "Select an available Base character to change gear.")
	if live:
		lock_hint = InventoryScreen.LIVE_WEAPON_ONLY

	var view := View.new()
	view.widgets = widgets
	view.actions = actions
	view.inspect = actions.get("inspect_item", Callable())
	view.can_act = can_act
	view.live = live
	view.queued_id = queued_id
	view.show_stash = show_stash
	view.stash_full = stash_full
	view.pack_full = full
	view.lock_hint = lock_hint
	view.equipment = equipment
	for entry: Dictionary in inventory:
		view.packed[String(entry.get("item_instance_id", ""))] = entry
	for entry: Dictionary in stash:
		view.stashed[String(entry.get("item_instance_id", ""))] = entry

	var root := Control.new()
	root.name = "PackPopup"
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.z_index = POPUP_Z_INDEX
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	root.set_meta("pack_view", view)
	var scrim := ColorRect.new()
	scrim.name = "PackScrim"
	scrim.color = Color(0.02, 0.03, 0.05, 0.74)
	scrim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	scrim.mouse_filter = Control.MOUSE_FILTER_STOP
	root.add_child(scrim)
	var center := CenterContainer.new()
	center.name = "PackCenter"
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(center)
	var panel := widgets._panel()
	panel.name = "PackAndEquipment"
	panel.add_theme_constant_override("separation", 10)
	center.add_child(panel)

	# --- Title, capacity and close -------------------------------------------------------
	var header := HBoxContainer.new()
	header.name = "InventoryHeader"
	header.add_theme_constant_override("separation", 12)
	var title := widgets.styled_label("PACK & EQUIPMENT", &"HeadingLabel")
	title.name = "PackTitle"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)
	var capacity := widgets.chip("%d / %d" % [inventory.size(), V101ProfileItems.PACK_CAPACITY],
		&"ChipDanger" if full else &"ChipGold")
	capacity.name = "CapacityChip"
	header.add_child(capacity)
	var close_action: Callable = actions.get("close_pack", Callable())
	if not close_action.is_valid():
		close_action = root.hide
	var close := widgets._button("CLOSE", close_action)
	close.name = "PackClose"
	close.custom_minimum_size = Vector2(120.0, 44.0)
	close.tooltip_text = "Close the Pack (Escape)."
	view.close_button = close
	header.add_child(close)
	panel.add_child(header)
	if warn_stash_at_header:
		var stash_hint := InventoryScreen.notice(widgets, "Shared Stash is full. Take an item to make space.", true)
		stash_hint.name = "SharedStashFullHint"
		panel.add_child(stash_hint)

	var body := HBoxContainer.new()
	body.name = "PackBody"
	body.add_theme_constant_override("separation", 28)
	panel.add_child(body)

	# --- Left: Pack grid and (menu only) Shared Stash grid ------------------------------------
	var left := VBoxContainer.new()
	left.name = "PackColumn"
	left.add_theme_constant_override("separation", 8)
	left.custom_minimum_size.x = GRID_WIDTH
	body.add_child(left)
	left.add_child(widgets.styled_label("PACK", &"MutedLabel"))
	var pack_grid := _grid("PackGrid")
	left.add_child(pack_grid)
	_fill_grid(pack_grid, inventory, PACK_CELLS, "Item_", "EmptyCell_", view, widgets, new_pack_item)
	if inventory.is_empty():
		var empty := widgets.styled_label("The pack is empty. Gear dropped by enemies lands here.", &"MutedLabel")
		empty.name = "EmptyPack"
		empty.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		empty.custom_minimum_size.x = GRID_WIDTH
		left.add_child(empty)
	if show_stash:
		_add_stash_section(left, stash, full, stash_full and not warn_stash_at_header, view, widgets)

	# --- Right: stats, notices, equipment slots, comparison and actions ----------------------
	var right := VBoxContainer.new()
	right.name = "DetailColumn"
	right.add_theme_constant_override("separation", 8)
	right.custom_minimum_size.x = DETAIL_WIDTH
	right.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(right)
	var stats: Dictionary = model.get("stats", {})
	var stat_row := HBoxContainer.new()
	stat_row.name = "StatRow"
	if model.get("w2_playtest") == true:
		widgets.build_stat_chips(stat_row, stats, true, state != "MENU")
	else:
		stat_row.add_theme_constant_override("separation", 8)
		for pair: Array in [["HP", "max_hp"], ["P ATK", "physical_atk"], ["M ATK", "magic_atk"],
				["P DEF", "physical_def"], ["M DEF", "magic_def"]]:
			var chip := widgets.chip("%s  %d" % [pair[0], int(stats.get(pair[1], 0))])
			chip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			(chip.get_child(0) as Label).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			stat_row.add_child(chip)
	right.add_child(stat_row)

	var lost_drop := String(model.get("last_message", "")).to_lower().contains("inventory full")
	if lost_drop or full:
		var intro := "Pack full. The last drop was lost." if lost_drop else "Pack full. New drops can be lost."
		var how := (" Return to Menu to store an item in Shared Stash. Weapon SWAP still works in place." if live
			else " Store an item in Shared Stash to make space." if show_stash and not stash_full
			else " Shared Stash is also full." if show_stash else "")
		var hint := InventoryScreen.notice(widgets, intro + how, true)
		hint.name = "TypedPackCapacityHint"
		right.add_child(hint)
	var guide_text := "Use SWAP to replace equipped gear. The old item goes back to Pack." if can_act else lock_hint
	if not queued_id.is_empty():
		guide_text = InventoryScreen.LIVE_SWAP_QUEUED
	var guide := InventoryScreen.notice(widgets, guide_text, not can_act and not live)
	guide.get_child(0).name = "PackLoadoutGuide"
	right.add_child(guide)
	var loadout_feedback := widgets.styled_label("", &"BodyLabel")
	loadout_feedback.name = "PackLoadoutFeedback"
	loadout_feedback.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	loadout_feedback.custom_minimum_size.x = DETAIL_WIDTH
	loadout_feedback.hide()
	right.add_child(loadout_feedback)

	var request_salvage: Callable = actions.get("request_pack_salvage", Callable()) if can_act else Callable()
	var detail_box := _detail_card(view, widgets, request_salvage.is_valid())
	right.add_child(detail_box)
	var salvage_prompt: Dictionary = model.get("salvage_confirmation", {}) if request_salvage.is_valid() else {}
	if not salvage_prompt.is_empty():
		detail_box.hide()
		right.add_child(_salvage_confirmation_panel(widgets, actions, salvage_prompt))

	var slot_scroll := ScrollContainer.new()
	slot_scroll.name = "EquipmentSlotsScroll"
	slot_scroll.custom_minimum_size.y = 240.0
	slot_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	slot_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	slot_scroll.follow_focus = true
	right.add_child(slot_scroll)
	var slot_list := VBoxContainer.new()
	slot_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slot_list.add_theme_constant_override("separation", 6)
	slot_scroll.add_child(slot_list)
	var request_unequip: Callable = actions["unequip"]
	var inspect: Callable = view.inspect
	for slot_key: Variant in model.get("equipment_slots", []):
		var slot := String(slot_key)
		var equipped: Dictionary = equipment.get(slot, {})
		var look := View._typed_look(equipped, slot)
		var copy_id := String(equipped.get("item_instance_id", ""))
		var slot_card := InventoryScreen.card(look, not equipped.is_empty(), slot, true, copy_id, true)
		slot_card.name = "Slot_%s" % slot
		var side: HBoxContainer = slot_card.get_meta("side")
		if not equipped.is_empty():
			var unequip := widgets._button("UNEQUIP", func(): request_unequip.call(StringName(slot)))
			unequip.name = "Unequip_%s" % slot
			InventoryScreen.compact(unequip)
			Widgets.set_disabled(unequip, not can_act)
			if not can_act:
				unequip.tooltip_text = lock_hint
			if inspect.is_valid():
				side.add_child(_inspect_button(widgets, inspect, String(equipped["item_instance_id"])))
			side.add_child(unequip)
		slot_list.add_child(slot_card)
	view.slot_list = slot_list
	view.present({})
	return {"root": root, "panel": panel, "scroll": slot_scroll, "loadout_feedback": loadout_feedback,
		"inspect": view.present}


## Where keyboard focus lands: the selected item's cell (a rebuild must not move the selection),
## else the first filled Pack cell, else Close.
static func default_focus(root: Control) -> Control:
	var view: View = root.get_meta("pack_view", null)
	if view != null and view.cells.has(view.selected_id):
		return view.cells[view.selected_id]
	var grid := root.find_child("PackGrid", true, false)
	if grid != null:
		for cell: Node in grid.get_children():
			if cell is Button:
				return cell as Control
	return root.find_child("PackClose", true, false) as Control


static func _grid(grid_name: String) -> GridContainer:
	var grid := GridContainer.new()
	grid.name = grid_name
	grid.columns = COLUMNS
	grid.add_theme_constant_override("h_separation", CELL_GAP)
	grid.add_theme_constant_override("v_separation", CELL_GAP)
	return grid


## Always `slots` children (never fewer, so the grid shape is stable); free slots are faint outlines.
static func _fill_grid(grid: GridContainer, items: Array, slots: int, item_prefix: String,
		empty_prefix: String, view: View, widgets: Widgets, new_item: String) -> void:
	for index: int in maxi(slots, items.size()):
		if index < items.size():
			var entry: Dictionary = items[index]
			var id := String(entry.get("item_instance_id", ""))
			var cell := _item_cell(entry, id, item_prefix, view, widgets, id == new_item)
			grid.add_child(cell)
			view.cells[id] = cell
		else:
			grid.add_child(_empty_cell(empty_prefix + str(index + 1)))


static func _item_cell(entry: Dictionary, id: String, prefix: String, view: View, widgets: Widgets,
		is_new: bool) -> Button:
	var look := View._typed_look(entry, String(entry.get("slot_id", "")))
	var quality := String(entry.get("quality_id", ""))
	var cell := Button.new()
	cell.name = prefix + id
	cell.custom_minimum_size = Vector2(CELL_EXTENT, CELL_EXTENT)
	cell.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	cell.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	cell.focus_mode = Control.FOCUS_ALL
	cell.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	cell.set_meta("tint", QUALITY_TINTS.get(quality, GearIcon.tier_color(look.tier)))
	cell.set_meta("item_id", id)
	var number := id.trim_prefix("item_")
	var copy := ("#" + number) if id.begins_with("item_") and number.is_valid_int() else ""
	cell.tooltip_text = "%s%s · %s · %s" % [look.display_name, (" " + copy) if not copy.is_empty() else "",
		quality.capitalize(), GearIcon.tier_name(look.tier)]
	View._style_cell(cell, false)
	var content := VBoxContainer.new()
	content.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	content.offset_top = 4.0
	content.add_theme_constant_override("separation", 0)
	content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cell.add_child(content)
	var icon: Control = GearIcon.create(look, float(Widgets.PACK_ICON_EXTENT), look.tier == 0)
	icon.name = "ItemIcon"
	icon.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	content.add_child(icon)
	if not copy.is_empty():
		var number_label := Label.new()
		number_label.name = "ItemCopyNumber"
		number_label.theme_type_variation = &"MutedLabel"
		number_label.add_theme_font_size_override("font_size", VoidTokens.FONT_MIN)
		number_label.add_theme_color_override("font_color", VoidTokens.INK)
		number_label.text = copy
		number_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		number_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		content.add_child(number_label)
	if is_new:
		var tag := PanelContainer.new()
		tag.name = "NewLoot_%s" % id
		tag.theme_type_variation = &"ChipGold"
		tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tag.anchor_left = 1.0
		tag.anchor_right = 1.0
		# Overhangs the cell's top-right corner into the grid gap so the icon stays readable.
		tag.offset_left = 6.0
		tag.offset_right = 6.0
		tag.offset_top = -12.0
		tag.offset_bottom = -12.0
		var ribbon := StyleBoxFlat.new()
		ribbon.bg_color = Color("2b2210")
		ribbon.border_color = VoidTokens.GOLD
		ribbon.set_border_width_all(1)
		ribbon.set_corner_radius_all(10)
		ribbon.content_margin_left = 6.0
		ribbon.content_margin_right = 6.0
		ribbon.content_margin_top = 0.0
		ribbon.content_margin_bottom = 0.0
		tag.add_theme_stylebox_override("panel", ribbon)
		tag.grow_horizontal = Control.GROW_DIRECTION_BEGIN
		tag.grow_vertical = Control.GROW_DIRECTION_END
		var tag_label := Label.new()
		tag_label.text = "NEW"
		tag_label.theme_type_variation = &"ChipLabel"
		tag_label.add_theme_font_size_override("font_size", VoidTokens.FONT_MIN)
		tag_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tag.add_child(tag_label)
		cell.add_child(tag)
	cell.focus_entered.connect(view.select.bind(id))
	cell.pressed.connect(view.select.bind(id))
	cell.gui_input.connect(view.zone_input.bind(cell))
	return cell


static func _empty_cell(cell_name: String) -> PanelContainer:
	var cell := PanelContainer.new()
	cell.name = cell_name
	cell.custom_minimum_size = Vector2(CELL_EXTENT, CELL_EXTENT)
	cell.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cell.focus_mode = Control.FOCUS_NONE
	var outline := StyleBoxFlat.new()
	outline.bg_color = Color(1.0, 1.0, 1.0, 0.02)
	outline.border_color = Color(1.0, 1.0, 1.0, 0.10)
	outline.set_border_width_all(1)
	outline.set_corner_radius_all(VoidTokens.RADIUS_CONTROL)
	cell.add_theme_stylebox_override("panel", outline)
	return cell


## Selection is a style swap, not a toggle: a toggle flips back on release after a focus-select.
static func _add_stash_section(left: VBoxContainer, stash: Array, pack_full: bool, show_full_notice: bool,
		view: View, widgets: Widgets) -> void:
	var heading := widgets.styled_label("SHARED STASH  %d / %d" % [
		stash.size(), V101ProfileItems.SHARED_STASH_CAPACITY], &"MutedLabel")
	heading.name = "SharedStashHeading"
	left.add_child(heading)
	if show_full_notice:
		var message := ("Shared Stash and Pack are full. TAKE needs a free Pack slot." if pack_full
			else "Shared Stash is full. Take an item to make space.")
		var hint := InventoryScreen.notice(widgets, message, true)
		hint.name = "SharedStashFullHint"
		left.add_child(hint)
	var grid := _grid("StashGrid")
	left.add_child(grid)
	_fill_grid(grid, stash, STASH_CELLS, "StashItem_", "EmptyStash_", view, widgets, "")
	if stash.is_empty():
		var empty := widgets.styled_label("Shared Stash is empty. Store an item from Pack.", &"MutedLabel")
		empty.name = "EmptyStash"
		empty.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		empty.custom_minimum_size.x = GRID_WIDTH
		left.add_child(empty)


static func _inspect_button(widgets: Widgets, inspect: Callable, id: String) -> Button:
	var button := widgets._button("VIEW", func(): inspect.call(id))
	button.name = "Inspect_" + id
	button.tooltip_text = "View this exact item's rolls and compare with its equipped slot."
	InventoryScreen.compact(button)
	return button


## V2 slot and tier come from the committed projection; family labels use exact template IDs.
static func _salvage_confirmation_panel(widgets: Widgets, actions: Dictionary, quote: Dictionary) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.name = "PackSalvageConfirmation"
	panel.theme_type_variation = &"ChipDanger"
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 8)
	panel.add_child(column)
	var title := View._typed_name(StringName(quote["template_id"]))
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


## Same-slot comparison (read-only) and the actions for the selected item, in one card.
static func _detail_card(view: View, widgets: Widgets, with_salvage: bool) -> PanelContainer:
	var box := PanelContainer.new()
	box.name = "ItemDetail"
	box.theme_type_variation = &"Chip"
	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 8)
	box.add_child(root)
	view.prompt = widgets.styled_label("Select an item in the grid to inspect its rolls.", &"MutedLabel")
	view.prompt.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	view.prompt.custom_minimum_size.x = 60
	root.add_child(view.prompt)
	view.columns = HBoxContainer.new()
	view.columns.name = "ItemComparison"
	view.columns.add_theme_constant_override("separation", 12)
	root.add_child(view.columns)
	view.selected_rolls = _roll_column(widgets, view.columns, "SelectedItemRolls")
	view.equipped_rolls = _roll_column(widgets, view.columns, "EquippedItemRolls")
	view.columns.hide()
	view.action_row = HBoxContainer.new()
	view.action_row.name = "ItemActions"
	view.action_row.add_theme_constant_override("separation", 8)
	root.add_child(view.action_row)
	view.action_box = HBoxContainer.new()
	view.action_box.name = "ItemActionButtons"
	view.action_box.add_theme_constant_override("separation", 8)
	view.action_row.add_child(view.action_box)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	view.action_row.add_child(spacer)
	if with_salvage:
		view.salvage_button = widgets._button("SALVAGE", view._on_salvage_pressed)
		view.salvage_button.name = "OpenPackSalvage"
		view.salvage_button.size_flags_horizontal = Control.SIZE_SHRINK_END
		InventoryScreen.compact(view.salvage_button)
		view.action_row.add_child(view.salvage_button)
		view.salvage_button.hide()
	view.action_row.hide()
	return box


static func _roll_column(widgets: Widgets, parent: Control, node_name: String) -> Label:
	var label := widgets.styled_label("", &"MutedLabel")
	label.name = node_name
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size.x = 60
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(label)
	return label


