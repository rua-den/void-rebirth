extends GutTest
## B02: exact item comparison on the real typed Pack/Stash, without a save.
const MAIN := preload("res://game/presentation/mvp/mvp_main.tscn")
const Fixture = preload("res://tests/support/v101_mvp_scene_fixture.gd")
const Pack = preload("res://game/presentation/screens/inventory/pack_popup.gd")
const WeaponFacts = preload("res://game/presentation/mvp/skills/v101_active_skill_facts.gd")
const DIR := "user://saves_v101/w2_pack_inspection_test/"
var _main: Control
var _quit_policy: bool
var _catalog: Dictionary
var _store: ProfileSaveStore


func before_each() -> void:
	_quit_policy = get_tree().auto_accept_quit
	DirAccess.make_dir_recursive_absolute(DIR)
	for file: String in DirAccess.get_files_at(DIR):
		DirAccess.remove_absolute(DIR + file)
	_catalog = V101W1BattleContent.item_catalog()
	var wand: V101ItemTemplate = _catalog[&"w1_starter_wand"]
	# Test-only range: two same-template/quality copies must show different rolls.
	wand.main_roll_rules[0].maximum = 33
	wand.affix_rules.append(ItemRollRule.create(&"bronze", &"test_vitality", StatRegistry.MAX_HP,
		StatRegistry.PERCENT_BPS, 350, 350))
	var diag := ValidationResult.new()
	_store = ProfileSaveStore.create_v101(_catalog, diag, DIR)
	assert_not_null(_store, diag.summary())


func after_each() -> void:
	if is_instance_valid(_main):
		_main.free()
	get_tree().auto_accept_quit = _quit_policy
	for file: String in DirAccess.get_files_at(DIR):
		DirAccess.remove_absolute(DIR + file)
	DirAccess.remove_absolute(DIR)


func _runtime() -> V101ProfileRuntime:
	var diag := ValidationResult.new()
	var pilot := V101ConquestRewards.create_representative_pilot(_catalog, diag)
	var runtime := V101ProfileRuntime.create(_store, _catalog, diag, pilot)
	assert_not_null(runtime, diag.summary())
	assert_true(runtime.initialize(539316520).has_profile())
	return runtime


func _with_extra_wands(stash_count: int, extra_pack: int = 0) -> V101ProfileRuntime:
	var runtime := _runtime()
	var diag := ValidationResult.new()
	var profile := runtime.snapshot()
	var owner := V101ItemWireCodec.decode(profile, _catalog, diag)
	assert_not_null(owner, diag.summary())
	if owner == null:
		return runtime
	var rolls := V101W1BattleContent.starter_main_rolls(&"wand")
	rolls[0].value = 33
	for index: int in maxi(1, stash_count + extra_pack):
		var id := StringName("item_%d" % owner.next_item_counter())
		owner = owner.stage_admit(&"char_1", &"w1_starter_wand", &"bronze",
			rolls, [ItemRolledValue.create(&"test_vitality", StatRegistry.MAX_HP,
				StatRegistry.PERCENT_BPS, 350)], diag)
		assert_not_null(owner, diag.summary())
		if owner == null:
			return runtime
		if index < stash_count:
			owner = owner.stage_transfer(&"char_1", id, true, true, diag)
			assert_not_null(owner, diag.summary())
			if owner == null:
				return runtime
	profile.merge(V101ItemWireCodec.encode_item_fields(owner, diag), true)
	profile["characters"]["char_1"].merge(V101ItemWireCodec.encode_location(owner, &"char_1"), true)
	assert_true(_store.save_snapshot(SaveSnapshot.create(profile)).succeeded())
	return _runtime()


func _open(runtime: V101ProfileRuntime) -> void:
	_main = MAIN.instantiate() as Control
	_main.set_script(Fixture)
	assert_true(bool(_main.call("inject_fixture", null, runtime)))
	add_child(_main)
	await get_tree().process_frame
	await _press("MenuInventory")


func _press(id: String) -> void:
	var button := _main.find_child(id, true, false) as Button
	assert_not_null(button, id)
	if button != null:
		assert_false(button.disabled, id)
		if not button.disabled:
			button.pressed.emit()
	await get_tree().process_frame


func _text(node_name: String) -> String:
	var label := _main.find_child(node_name, true, false) as Label
	assert_not_null(label, node_name)
	return label.text if label != null else ""


func _files() -> Dictionary:
	var result := {}
	for file: String in DirAccess.get_files_at(DIR):
		result[file] = FileAccess.get_sha256(DIR + file)
	return result


func test_exact_copy_compares_same_slot_and_inspection_does_not_save() -> void:
	var runtime := _with_extra_wands(0)
	await _open(runtime)
	var before := runtime.snapshot()
	var bytes := _files()
	var revision := runtime.revision()
	var chest := _main.find_child("MenuInventory", true, false) as Button
	assert_not_null(chest)
	if chest != null:
		assert_string_contains(chest.text, "3 / 50")
		assert_not_null(chest.icon)
		if chest.icon != null:
			assert_eq(chest.icon.get_size(), Vector2(30, 30))
		assert_gt(chest.size.y, 30.0, "The glyph does not shrink the Pack pointer target.")
	var row := _main.find_child("Item_item_3", true, false) as Control
	assert_not_null(row)
	if row != null:
		var glyph := row.find_child("ItemIcon", true, false) as Control
		assert_not_null(glyph)
		if glyph != null:
			assert_gte(glyph.size.x, 48.0, "The icon is large inside its cell.")
			assert_true(row.get_global_rect().encloses(glyph.get_global_rect()))
		assert_gte(row.size.x, 48.0, "The cell is a generous pointer target.")
		assert_gte(row.size.y, 48.0, "The cell is a generous pointer target.")
	await _press("Item_item_3")
	assert_string_contains(_text("SelectedItemRolls"), "Starter Wand")
	assert_string_contains(_text("SelectedItemRolls"), "+33")
	assert_string_contains(_text("SelectedItemRolls"), "+3.5%")
	assert_string_contains(_text("EquippedItemRolls"), "Empty slot")
	assert_eq(runtime.snapshot(), before)
	assert_eq(runtime.revision(), revision)
	assert_eq(_files(), bytes)
	await _press("Item_item_2")
	await _press("Equip_item_2")
	await _press("Item_item_3")
	var changes := _main.find_child("PackShowChanges", true, false) as Button
	assert_true(changes.button_pressed, "A different item in an occupied slot defaults to Changes.")
	assert_eq(_text("ItemChangesCaption"), "Selected minus equipped · item rolls only")
	await _press("PackShowRolls")
	assert_string_contains(_text("SelectedItemRolls"), "Starter Wand")
	assert_string_contains(_text("EquippedItemRolls"), "Starter Wand")
	assert_string_contains(_text("EquippedItemRolls"), "+20")
	assert_string_contains(_text("SelectedItemRolls"), "test_vitality")
	await _press("Slot_weapon")
	assert_eq(_text("EquippedItemRolls"), "ALREADY EQUIPPED")
	assert_true(runtime.inspect_item(&"item_3", &"char_unknown", true).is_empty())
	var detached := runtime.inspect_item(&"item_3", &"char_1", true)
	detached["selected"]["main_rolls"][0]["value"] = 9999
	assert_eq(runtime.inspect_item(&"item_3", &"char_1", true)["selected"]["main_rolls"][0]["value"], 33)


func test_full_stash_reports_capacity_when_pack_has_room_and_can_inspect_owned_copy() -> void:
	var runtime := _with_extra_wands(V101ProfileItems.SHARED_STASH_CAPACITY)
	await _open(runtime)
	assert_eq(runtime.inventory_ids().size(), 2)
	assert_eq(runtime.stash_ids().size(), V101ProfileItems.SHARED_STASH_CAPACITY)
	assert_not_null(_main.find_child("SharedStashFullHint", true, false))
	assert_null(_main.find_child("TypedPackCapacityHint", true, false))
	await _press("Item_item_2")
	var deposit := _main.find_child("Deposit_item_2", true, false) as Button
	assert_not_null(deposit)
	if deposit != null:
		assert_true(deposit.disabled)
		assert_eq(deposit.tooltip_text, "Shared Stash is full.")
	await _press("StashItem_item_3")
	assert_string_contains(_text("SelectedItemRolls"), "Starter Wand")
	assert_string_contains(_text("SelectedItemRolls"), "+33")
	assert_string_contains(_text("SelectedItemRolls"), "+3.5%")
	assert_not_null(_main.find_child("Withdraw_item_3", true, false), "A Stash copy offers TAKE.")
	assert_true(runtime.inspect_item(&"item_3", &"char_1", false).is_empty())


func _cancel_key() -> InputEventKey:
	var event := InputEventKey.new()
	event.keycode = KEY_ESCAPE
	event.physical_keycode = KEY_ESCAPE
	event.pressed = true
	return event


func test_pack_opens_as_a_centered_modal_with_title_capacity_close_and_fixed_grids() -> void:
	var runtime := _with_extra_wands(0)
	await _open(runtime)
	await get_tree().process_frame
	var popup := _main.find_child("PackPopup", true, false) as Control
	assert_not_null(popup)
	var scrim := _main.find_child("PackScrim", true, false) as Control
	assert_eq(scrim.get_global_rect(), _main.get_viewport_rect(), "The scrim covers the whole screen.")
	assert_eq(scrim.mouse_filter, Control.MOUSE_FILTER_STOP)
	var chest := _main.find_child("MenuInventory", true, false) as Control
	assert_true(scrim.get_global_rect().encloses(chest.get_global_rect()), "The opener sits behind the scrim.")
	assert_false(Pack.allows_focus(popup, chest), "Background buttons cannot reclaim focus while Pack is open.")
	assert_gt(popup.z_index, 400, "Above the UI margin layer.")
	var panel := _main.find_child("PackAndEquipment", true, false) as Control
	var viewport := _main.get_viewport_rect()
	assert_true(viewport.encloses(panel.get_global_rect()), "The popup fits the canvas.")
	assert_lt(panel.get_global_rect().get_center().distance_to(viewport.get_center()), 40.0, "The popup is centred.")
	assert_eq((_main.find_child("PackTitle", true, false) as Label).text, "PACK & EQUIPMENT")
	assert_eq(((_main.find_child("CapacityChip", true, false) as Control).get_child(0) as Label).text, "3 / 50")
	assert_not_null(_main.find_child("PackClose", true, false))
	assert_eq((_main.find_child("PackGrid", true, false) as GridContainer).get_meta("slots"), 50)
	assert_eq((_main.find_child("PackGrid", true, false) as GridContainer).columns, 10, "The personal Pack uses a compact ten-column layout.")
	assert_eq((_main.find_child("StashGrid", true, false) as GridContainer).get_meta("slots"), 24)
	assert_eq((_main.find_child("PackGrid", true, false) as GridContainer).get_child_count(), 50, "Empty cells remain available for drops.")
	_press("PackClose")
	await get_tree().process_frame
	assert_null(_main.find_child("PackPopup", true, false))
	assert_false(bool(_main.get("_menu_inventory_open")))


func test_escape_closes_the_modal_and_returns_focus_to_the_opener() -> void:
	var runtime := _with_extra_wands(0)
	await _open(runtime)
	await get_tree().process_frame
	await get_tree().process_frame
	var focused := get_viewport().gui_get_focus_owner()
	assert_not_null(focused)
	assert_true((_main.find_child("PackPopup", true, false) as Control).is_ancestor_of(focused),
		"Opening moves keyboard focus into the popup.")
	_main.call("_unhandled_key_input", _cancel_key())
	await get_tree().process_frame
	await get_tree().process_frame
	assert_null(_main.find_child("PackPopup", true, false))
	assert_eq(get_viewport().gui_get_focus_owner(), _main.find_child("MenuInventory", true, false),
		"Focus returns to the control that opened the Pack.")
	assert_not_null(_main.find_child("StartRun", true, false), "The menu behind is intact.")


func test_keyboard_focus_cannot_leave_the_open_modal() -> void:
	var runtime := _with_extra_wands(0)
	await _open(runtime)
	await get_tree().process_frame
	var popup := _main.find_child("PackPopup", true, false) as Control
	var behind := _main.find_child("StartRun", true, false) as Button
	assert_not_null(behind)
	behind.focus_mode = Control.FOCUS_ALL
	behind.grab_focus()
	await get_tree().process_frame
	await get_tree().process_frame
	var focused := get_viewport().gui_get_focus_owner()
	assert_true(focused != null and popup.is_ancestor_of(focused), "Focus on a control behind the scrim is pulled back.")


func test_selecting_a_cell_shows_exact_compare_and_item_actions_without_saving() -> void:
	var runtime := _with_extra_wands(0)
	await _open(runtime)
	var before := runtime.snapshot()
	var bytes := _files()
	await _press("Item_item_3")
	assert_string_contains(_text("SelectedItemRolls"), "Starter Wand")
	assert_not_null(_main.find_child("Equip_item_3", true, false))
	assert_not_null(_main.find_child("Deposit_item_3", true, false))
	assert_not_null(_main.find_child("OpenPackSalvage", true, false))
	assert_null(_main.find_child("Equip_item_2", true, false), "Only the selected item has actions.")
	assert_eq(runtime.snapshot(), before)
	assert_eq(_files(), bytes, "Selecting is read-only.")


func _roll(stat: StringName, kind: StringName, value: int, affix: String = "") -> Dictionary:
	return {"stat_id": stat, "kind": kind, "value": value, "affix_id": affix}


func test_changes_union_keeps_order_duplicates_mixed_kinds_and_authored_zero() -> void:
	var selected := {"slot_id": "weapon", "item_instance_id": "item_3", "weapon_family": "sword",
		"main_rolls": [_roll(StatRegistry.PHYSICAL_ATK, StatRegistry.FLAT, 9),
			_roll(StatRegistry.PHYSICAL_ATK, StatRegistry.PERCENT_BPS, 350)],
		"affixes": [_roll(StatRegistry.PHYSICAL_ATK, StatRegistry.FLAT, 3, "extra_attack"),
			_roll(StatRegistry.PHYSICAL_DEF, StatRegistry.FLAT, 4, "warding"),
			_roll(StatRegistry.MOVE_SPEED, StatRegistry.FLAT, 0, "stillness")]}
	var equipped := {"slot_id": "weapon", "item_instance_id": "item_2", "weapon_family": "sword",
		"main_rolls": [_roll(StatRegistry.PHYSICAL_ATK, StatRegistry.FLAT, 10)],
		"affixes": [_roll(StatRegistry.ATTACK_SPEED, StatRegistry.FLAT, 300, "quick"),
			_roll(StatRegistry.PHYSICAL_ATK, StatRegistry.PERCENT_BPS, 350, "keen")]}
	var before := selected.duplicate(true)
	var rows := Pack.comparison_rows(selected, equipped)
	assert_eq(rows.size(), 5)
	if rows.size() != 5:
		return
	assert_eq(rows[0]["selected"], "+12")
	assert_eq(rows[0]["equipped"], "+10")
	assert_eq(rows[0]["difference"], "Physical Atk +2")
	assert_eq(rows[1]["kind"], StatRegistry.PERCENT_BPS)
	assert_eq(rows[1]["selected"], "+3.5%")
	assert_eq(rows[1]["difference"], "Physical Atk · Same")
	assert_eq(rows[2]["difference"], "Gain 4 Physical Def")
	assert_eq(rows[3]["selected"], "0 units/s")
	assert_eq(rows[3]["equipped"], "0")
	assert_eq(rows[3]["delta"], 0)
	assert_eq(rows[4]["selected"], "0")
	assert_eq(rows[4]["equipped"], "+3%")
	assert_eq(rows[4]["difference"], "Lose 3 pp Attack Speed")
	assert_false(Pack.is_upgrade(selected, equipped))
	assert_eq(selected, before, "Inspect data remains detached and unchanged.")
	# Exercise the real detail renderer as well as the pure comparison projection.
	var popup := await _mount_compare(selected, equipped)
	var table := popup.find_child("ItemChangeRows", true, false) as Control
	assert_not_null(table)
	if table == null:
		return
	assert_true(table.is_visible_in_tree())
	assert_eq(table.get_child_count(), rows.size())
	if table.get_child_count() != rows.size():
		return
	var columns: Array[float] = []
	var deltas := ["+2", "Same", "+4", "Same", "-3 pp"]
	for index: int in rows.size():
		var row: Node = table.get_child(index)
		var cells := row.find_children("*", "Label", true, false)
		var visible: Array[Label] = []
		for cell: Label in cells:
			if cell.is_visible_in_tree():
				visible.append(cell)
		visible.sort_custom(func(a: Label, b: Label) -> bool: return a.global_position.x < b.global_position.x)
		assert_eq(visible.size(), 4, "Distinct visible Stat / Equipped / Selected / Delta cells")
		if visible.size() != 4:
			continue
		assert_false(visible[0].text.contains("_"), "Use a display caption, not the stat key.")
		assert_false(visible[0].text.strip_edges().is_empty())
		assert_eq(visible[1].text, rows[index]["equipped"])
		assert_eq(visible[2].text, rows[index]["selected"])
		assert_string_contains(visible[3].text, deltas[index])
		for col: int in 4:
			var rect := visible[col].get_global_rect()
			if index == 0:
				columns.append(rect.position.x)
			elif columns.size() == 4:
				assert_almost_eq(rect.position.x, columns[col], 1.0, "Column alignment across rows")
			if col > 0:
				assert_gte(rect.position.x + 1.0, visible[col - 1].get_global_rect().end.x)
				assert_lt(rect.position.y, visible[0].get_global_rect().end.y, "One aligned row")
	(popup.find_child("PackShowRolls", true, false) as Button).pressed.emit()
	assert_false(table.is_visible_in_tree())
	for side: String in ["SelectedItemRolls", "EquippedItemRolls"]:
		var rolls := popup.find_child(side, true, false) as Pack.RollColumn
		assert_not_null(rolls, side)
		if rolls == null:
			continue
		assert_true(rolls.is_visible_in_tree(), side)
		assert_string_contains(rolls.text, "extra_attack" if side == "SelectedItemRolls" else "quick")
		var painted := []
		for i: int in rolls.rows.size():
			painted.append(rolls.row_line(i))
		assert_string_contains(" ".join(painted).to_lower(), "physical",
			"Every independently listed roll retains a readable stat caption; no apparent unlabeled parallel comparison.")
	equipped["slot_id"] = "boots"
	assert_true(Pack.comparison_rows(selected, equipped).is_empty())


func _push_key(code: Key) -> void:
	for down: bool in [true, false]:
		var key := InputEventKey.new()
		key.keycode = code
		key.physical_keycode = code
		key.pressed = down
		get_viewport().push_input(key)
		await get_tree().process_frame


func test_changes_and_rolls_are_keyboard_reachable_and_keep_action_identity() -> void:
	var runtime := _with_extra_wands(0)
	await _open(runtime)
	await _press("Item_item_2")
	await _press("Equip_item_2")
	var pack := _main.find_child("PackPopup", true, false) as Control
	var hashes := _files()
	var saved := runtime.snapshot()
	if Pack.focus_anchor(pack).get("pinned_id", "") != "":
		await _push_key(KEY_ESCAPE)
		assert_same(_main.find_child("PackPopup", true, false), pack, "Escape dismisses the worn item card.")
		assert_eq(Pack.focus_anchor(pack).get("pinned_id"), "")
	var item := _main.find_child("Item_item_3", true, false) as Button
	assert_not_null(item)
	if item == null:
		return
	item.grab_focus()
	var view := get_viewport()
	assert_same(view.gui_get_focus_owner(), item)
	await _push_key(KEY_ENTER)
	assert_eq(Pack.focus_anchor(pack).get("pinned_id"), "item_3")
	var changes := _main.find_child("PackShowChanges", true, false) as Button
	var rolls := _main.find_child("PackShowRolls", true, false) as Button
	var swap := _main.find_child("Equip_item_3", true, false) as Button
	var scroll := _main.find_child("ItemComparisonScroll", true, false) as ScrollContainer
	assert_not_null(swap, "Only the pinned candidate owns this Swap action.")
	if swap == null:
		return
	for expected: Control in [changes, rolls, scroll, swap]:
		await _push_key(KEY_TAB)
		assert_same(view.gui_get_focus_owner(), expected)
	rolls.grab_focus()
	await _push_key(KEY_ENTER)
	assert_true(rolls.button_pressed)
	assert_same(_main.find_child("Equip_item_3", true, false), swap)
	assert_eq(swap.text, "SWAP")
	var state := Pack.selection(pack)
	assert_eq(state["selected"]["item_instance_id"], "item_3")
	assert_eq(state["selected"]["main_rolls"][0]["value"], 33)
	assert_true(state["can_equip"])
	state["selected"]["item_instance_id"] = "invalid"
	assert_eq(Pack.selection(pack)["selected"]["item_instance_id"], "item_3")
	assert_eq(runtime.snapshot(), saved)
	assert_eq(_files(), hashes)


func test_many_changes_scroll_together_beneath_fixed_headers_at_720() -> void:
	var viewport := SubViewport.new()
	viewport.size = Vector2i(1280, 720)
	add_child_autofree(viewport)
	var selected := {"item_instance_id": "item_3", "template_id": "w1_starter_wand", "slot_id": "weapon",
		"tier": 1, "quality_id": "silver", "weapon_family": "wand", "main_rolls": []}
	var equipped := {"item_instance_id": "item_2", "template_id": "w1_starter_sword", "slot_id": "weapon",
		"tier": 1, "quality_id": "bronze", "weapon_family": "sword", "affixes": []}
	for stat: StringName in StatRegistry.INTEGER_IDS:
		selected["main_rolls"].append(_roll(stat, StatRegistry.FLAT, 10))
		if StatRegistry.allows_percent(stat):
			equipped["affixes"].append(_roll(stat, StatRegistry.PERCENT_BPS, 125, "extraordinary_warding"))
	var build := Pack.build({"app_state": "MENU", "inventory": [selected], "equipment": {"weapon": equipped}},
		true, preload("res://game/presentation/ui/shared/ui_widgets.gd").new(),
		{"equip": func(_id: String): pass, "unequip": func(_slot: StringName): pass})
	var popup: Control = build["root"]
	viewport.add_child(popup)
	# Match the production mount point: the full-rect popup is parented under a
	# viewport-sized UI layer, which SubViewport children do not supply implicitly.
	popup.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	popup.size = Vector2(viewport.size)
	build["inspect"].call({"selected": selected, "equipped": equipped})
	(popup.find_child("Item_item_3", true, false) as Button).pressed.emit()
	for frame: int in 3:
		await get_tree().process_frame
	var headers := [popup.find_child("SelectedItemHeader", true, false) as Control,
		popup.find_child("EquippedItemHeader", true, false) as Control]
	var action := popup.find_child("Equip_item_3", true, false) as Button
	var scroll := popup.find_child("ItemComparisonScroll", true, false) as ScrollContainer
	var rows := popup.find_child("ItemChangeRows", true, false)
	var actions_bounds := action.get_global_rect()
	var headers_bounds: Array[Rect2] = [headers[0].get_global_rect(), headers[1].get_global_rect()]
	var bounds := Rect2(Vector2.ZERO, Vector2(viewport.size))
	assert_true(bounds.encloses((build["panel"] as Control).get_global_rect()))
	assert_true(bounds.encloses(actions_bounds))
	assert_false(scroll.get_global_rect().intersects(headers_bounds[0]))
	assert_false(scroll.get_global_rect().intersects(actions_bounds))
	assert_eq(rows.get_child_count(), 14)
	assert_gt(scroll.get_v_scroll_bar().max_value, scroll.get_v_scroll_bar().page)
	var key := InputEventAction.new()
	key.action = &"ui_page_down"
	key.pressed = true
	scroll.grab_focus()
	viewport.push_input(key)
	await get_tree().process_frame
	assert_gt(scroll.scroll_vertical, 0, "A focused comparison scrolls by keyboard.")
	assert_eq(headers[0].get_global_rect(), headers_bounds[0])
	assert_eq(headers[1].get_global_rect(), headers_bounds[1])
	assert_eq(action.get_global_rect(), actions_bounds)
	assert_string_contains((popup.find_child("PackWeaponFamilyChange", true, false) as Label).text,
		"Sword → Wand · Weapon skills change")
	var passive: String = popup.find_child("PackWeaponPassive", true, false).text
	assert_string_contains(passive, "Equipped family · Sword")
	assert_false(passive.contains("Equipped family · Wand"))


# The pre-increase and expanded profiles use the same closed V2 wire shape.
func test_pack_restore_reads_old_24_unchanged_and_accepts_25_through_50_only() -> void:
	var profile := _runtime().snapshot()
	var pack: Array = profile["characters"]["char_1"]["inventory"]
	while pack.size() < 24:
		_append_wire_copy(profile, pack)
	var receipt := _store.save_snapshot(SaveSnapshot.create(profile))
	assert_true(receipt.succeeded(), receipt.diagnostics.summary())
	var bytes := _files()
	var cold := ProfileSaveStore.create_v101(_catalog, ValidationResult.new(), DIR)
	var loaded := cold.load_snapshot()
	assert_true(loaded.has_profile(), loaded.diagnostics.summary())
	if loaded.has_profile():
		assert_eq(loaded.snapshot.duplicate_data(), profile)
	assert_eq(_files(), bytes, "Opening an earlier 24-item V2 profile must not rewrite it.")
	for count: int in range(25, 51):
		_append_wire_copy(profile, pack)
		var decoded := V101ProfileSaveCodec.decode(JSON.stringify(profile), _catalog)
		assert_true(decoded.diagnostics.is_valid(), "Pack size %d" % count)
		if decoded.items != null:
			assert_eq(decoded.items.inventory(&"char_1").size(), count)
			assert_eq(decoded.data["item_instances"], profile["item_instances"])
		var saved := _store.save_snapshot(SaveSnapshot.create(profile))
		assert_true(saved.succeeded(), saved.diagnostics.summary())
		var reopened := ProfileSaveStore.create_v101(_catalog, ValidationResult.new(), DIR).load_snapshot()
		assert_true(reopened.has_profile(), reopened.diagnostics.summary())
		if reopened.has_profile():
			assert_eq(reopened.snapshot.duplicate_data(), profile)
	var accepted_bytes := _files()
	assert_eq(accepted_bytes.size(), 2, "Both save copies exist before rejected 51st entry.")
	_append_wire_copy(profile, pack)
	assert_true(V101ProfileSaveCodec.validate(profile, _catalog).has_code(V101ProfileItems.CODE_FULL))
	assert_false(_store.save_snapshot(SaveSnapshot.create(profile)).succeeded())
	assert_eq(_files(), accepted_bytes, "Pack 51 cannot change either durable copy.")


func test_wire_rejects_stash_25_but_retains_stash_24() -> void:
	var profile := _runtime().snapshot()
	var stash: Array = profile["shared_stash"]
	while stash.size() < 24:
		_append_wire_copy(profile, stash)
	var decoded := V101ProfileSaveCodec.decode(JSON.stringify(profile), _catalog)
	assert_true(decoded.diagnostics.is_valid(), decoded.diagnostics.summary())
	if decoded.items != null:
		assert_eq(decoded.items.shared_stash().size(), 24)
	assert_true(_store.save_snapshot(SaveSnapshot.create(profile)).succeeded())
	var accepted_bytes := _files()
	assert_eq(accepted_bytes.size(), 2, "Both save copies exist before rejected 25th stash entry.")
	_append_wire_copy(profile, stash)
	assert_false(V101ProfileSaveCodec.validate(profile, _catalog).is_valid())
	assert_false(_store.save_snapshot(SaveSnapshot.create(profile)).succeeded())
	assert_eq(_files(), accepted_bytes, "Stash 25 cannot change either durable copy.")


func _append_wire_copy(profile: Dictionary, into: Array) -> void:
	var count: int = int(profile["next_item_counter"])
	var id := "item_%d" % count
	var row: Dictionary = profile["item_instances"]["item_1"].duplicate(true)
	row["instance_id"] = id
	profile["item_instances"][id] = row
	into.append(id)
	profile["next_item_counter"] = count + 1


func test_long_localized_details_stay_readable_and_actions_fixed() -> void:
	var runtime := _with_extra_wands(0)
	await _open(runtime)
	var before := runtime.snapshot()
	var bytes := _files()
	var revision := runtime.revision()
	await _press("Item_item_3")
	var popup := _main.find_child("PackPopup", true, false) as Control
	var view: Pack.View = popup.get_meta("pack_view")
	var header := view.selected_header
	var scroll := popup.find_child("ItemComparisonScroll", true, false) as ScrollContainer
	var actions := popup.find_child("ItemActions", true, false) as Control
	var button := popup.find_child("Equip_item_3", true, false) as Button
	for title: String in ["Storm-forged apprentice's wand of the forgotten northern watch",
			"Quyền trượng của người canh gác thành trì phương Bắc lãng quên"]:
		header.configure(title, 0, "SELECTED", title, "Silver", Color.WHITE, [])
		await get_tree().process_frame
		await get_tree().process_frame
		assert_eq(header.title_px, VoidTokens.FONT_ITEM_NAME)
		assert_gte(header.size.y + 1, header.header_height(), "The long title fits its measured wrapped height.")
		var fixed := actions.get_global_rect()
		assert_false(scroll.get_global_rect().intersects(fixed))
		assert_true(view.item_card.get_global_rect().grow(1).encloses(button.get_global_rect()))
		assert_gte(button.size.y, float(VoidTokens.UI_ACTION_MIN_HEIGHT))
		scroll.scroll_vertical = int(scroll.get_v_scroll_bar().max_value)
		await get_tree().process_frame
		assert_eq(actions.get_global_rect(), fixed)
	assert_eq(runtime.snapshot(), before)
	assert_eq(runtime.revision(), revision)
	assert_eq(_files(), bytes)

## Mount the production Pack against its public detached inspect/quote presentation seam.
func _mount_compare(selected: Dictionary, equipped: Dictionary, quote: Dictionary = {}, screen_size: Vector2i = Vector2i(1920, 1080), product_canvas: bool = false) -> Control:
	var viewport := SubViewport.new()
	viewport.size = screen_size
	if product_canvas:
		viewport.size_2d_override = Vector2i(1920, 1080)
		viewport.size_2d_override_stretch = true
	add_child_autofree(viewport)
	var left := selected.duplicate(true)
	var right := equipped.duplicate(true)
	for item: Dictionary in [left, right]:
		item.merge({"template_id": "w1_starter_sword", "tier": 1, "quality_id": "bronze"}, false)
	var build := Pack.build({"app_state": "MENU", "inventory": [left], "equipment": {"weapon": right}},
		true, preload("res://game/presentation/ui/shared/ui_widgets.gd").new(),
		{"equip": func(_id: String): pass, "unequip": func(_slot: StringName): pass})
	var popup: Control = build["root"]
	viewport.add_child(popup)
	popup.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	popup.size = Vector2(viewport.size_2d_override if product_canvas else viewport.size)
	build["inspect"].call({"selected": left, "equipped": right, "gear_quote": quote})
	(popup.find_child("Item_" + String(left["item_instance_id"]), true, false) as Button).pressed.emit()
	await wait_process_frames(3)
	return popup


func _visible_fact(root: Control, id: String) -> String:
	var node := root.find_child(id, true, false) as Control
	assert_not_null(node, id)
	if node == null:
		return ""
	assert_true(node.is_visible_in_tree(), id)
	var lines := PackedStringArray()
	if node is Label:
		lines.append((node as Label).text)
	for child: Label in node.find_children("*", "Label", true, false):
		if child.is_visible_in_tree():
			lines.append(child.text)
	return " ".join(lines)


func test_positive_score_with_loss_is_tradeoff_not_upgrade() -> void:
	var selected := {"slot_id": "weapon", "item_instance_id": "item_3", "weapon_family": "sword",
		"main_rolls": [_roll(StatRegistry.PHYSICAL_ATK, StatRegistry.FLAT, 35), _roll(StatRegistry.PHYSICAL_DEF, StatRegistry.FLAT, 3)]}
	var equipped := {"slot_id": "weapon", "item_instance_id": "item_1", "weapon_family": "sword",
		"main_rolls": [_roll(StatRegistry.PHYSICAL_ATK, StatRegistry.FLAT, 15), _roll(StatRegistry.PHYSICAL_DEF, StatRegistry.FLAT, 8)]}
	var quote := {"id": "item_3", "level": 0, "cap": 8, "locked": false, "reason": "", "score": 38, "equipped_score": 23}
	assert_false(Pack.is_upgrade(selected, equipped))
	var popup := await _mount_compare(selected, equipped, quote)
	var score := _visible_fact(popup, "ItemScoreValue")
	assert_string_contains(score, "38")
	var verdict := _visible_fact(popup, "ItemVerdict").to_lower()
	assert_string_contains(verdict, "trade")
	assert_string_contains(verdict, "physical def")
	assert_false(verdict.contains("upgrade"))


func test_weapon_kit_visible_without_hover_and_family_change_is_explicit() -> void:
	var runtime := _with_extra_wands(0)
	await _open(runtime)
	await _press("Item_item_1")
	await _press("Equip_item_1")
	var before := runtime.snapshot()
	var rev := runtime.revision()
	var bytes := _files()
	await _press("Item_item_3")
	var inspect := runtime.inspect_item(&"item_3", &"char_1", true)
	var family := StringName(inspect["selected"]["weapon_family"])
	assert_eq(family, &"wand")
	assert_eq(StringName(inspect["equipped"]["weapon_family"]), &"sword")
	var facts := WeaponFacts.for_family(family)
	for role: String in ["normal", "active", "passive"]:
		var visible := _visible_fact(_main, "Weapon" + role.capitalize())
		var tip := String(facts[role]["tip"])
		# Permit separate labels / line wrapping, but not tooltip-only facts.
		for part: String in tip.split(" · "):
			assert_string_contains(visible.to_lower(), part.to_lower())
	assert_string_contains(_visible_fact(_main, "WeaponActive"), WeaponFacts.seconds_text(facts["active"]["cooldown_ticks"]))
	var change := _visible_fact(_main, "PackWeaponFamilyChange")
	for expected: String in ["Sword", "Wand", "Physical", "Magic"]:
		assert_string_contains(change, expected)
	assert_eq(runtime.snapshot(), before)
	assert_eq(runtime.revision(), rev)
	assert_eq(_files(), bytes)


func test_unsupported_weapon_active_has_no_invented_cooldown_or_effect() -> void:
	var left := {"slot_id": "weapon", "item_instance_id": "item_3", "weapon_family": "unregistered",
		"main_rolls": [_roll(StatRegistry.PHYSICAL_ATK, StatRegistry.FLAT, 3)]}
	var right := left.duplicate(true)
	right["weapon_family"] = "sword"
	right["item_instance_id"] = "item_1"
	var popup := await _mount_compare(left, right)
	var active := _visible_fact(popup, "WeaponActive")
	assert_false(active.strip_edges().is_empty(), "Explicit unavailable state")
	var fabricated := RegEx.new()
	assert_eq(fabricated.compile("[0-9]+([.][0-9]+)?[ ]*(s\\b|%|mana|energy)"), OK)
	var selected_fact := active.get_slice("\n", active.get_slice_count("\n") - 1)
	assert_eq(selected_fact, "Selected: Not available")
	assert_null(fabricated.search(selected_fact.to_lower()), "No invented duration, effect or cost for unsupported candidate")

func test_cinderforged_header_keeps_words_at_32_and_both_sides_top_aligned() -> void:
	for screen_size: Vector2i in [Vector2i(1920, 1080), Vector2i(1280, 720)]:
		var left := {"slot_id": "weapon", "item_instance_id": "item_3", "weapon_family": "sword",
			"main_rolls": [_roll(StatRegistry.PHYSICAL_ATK, StatRegistry.FLAT, 62)]}
		var right := left.duplicate(true)
		right["item_instance_id"] = "item_1"
		var popup := await _mount_compare(left, right, {}, screen_size)
		var view: Pack.View = popup.get_meta("pack_view")
		var header := view.selected_header
		header.configure("Cinderforged Sword", 0, "SELECTED", "Cinderforged Sword",
			"Gold · Tier II", Color.WHITE, [])
		view.equipped_header.configure("Starter Sword", 0, "EQUIPPED", "Starter Sword",
			"Bronze · Starter", Color.WHITE, [])
		await wait_process_frames(3)
		assert_eq(header.title_px, 32)
		var font := header.get_theme_font(&"font", &"Label")
		assert_gte(header._header_room() + 1.0,
			font.get_string_size("Cinderforged", HORIZONTAL_ALIGNMENT_LEFT, -1, header.title_px).x,
			"Native finding: enough width for the whole word, not Cinderforge / d Sword.")
		assert_almost_eq(header.get_global_rect().position.y,
			view.equipped_header.get_global_rect().position.y, 1.0,
			"Top-align captions and icons even when one name wraps.")
		assert_gte(header.size.y + 1, header.header_height())


func test_weapon_and_tradeoff_decision_strings_are_localized_in_vietnamese() -> void:
	var old_locale := TranslationServer.get_locale()
	preload("res://game/presentation/ui/shared/vietnamese.gd").apply(1)
	var selected := {"slot_id": "weapon", "item_instance_id": "item_3", "weapon_family": "sword",
		"main_rolls": [_roll(StatRegistry.PHYSICAL_ATK, StatRegistry.FLAT, 35), _roll(StatRegistry.PHYSICAL_DEF, StatRegistry.FLAT, 3)]}
	var equipped := {"slot_id": "weapon", "item_instance_id": "item_1", "weapon_family": "sword",
		"main_rolls": [_roll(StatRegistry.PHYSICAL_ATK, StatRegistry.FLAT, 15), _roll(StatRegistry.PHYSICAL_DEF, StatRegistry.FLAT, 8)]}
	for screen_size: Vector2i in [Vector2i(1920, 1080), Vector2i(1280, 720)]:
		var popup := await _mount_compare(selected, equipped, {}, screen_size)
		var verdict := _visible_fact(popup, "ItemVerdict")
		assert_string_contains(verdict, "Đánh đổi")
		assert_string_contains(verdict, "Giảm")
		assert_string_contains(verdict.to_lower(), "thủ vật lý")
		for pair: Array in [["WeaponNormal", "Đòn thường"], ["WeaponActive", "Chủ động"], ["WeaponPassive", "Bị động"]]:
			var role := _visible_fact(popup, pair[0])
			assert_string_contains(role, pair[1])
			assert_false(role.contains("Selected:"))
		var active := _visible_fact(popup, "WeaponActive")
		assert_string_contains(active, "hồi chiêu")
		for pair: Array in [["ColumnStat", "Chỉ số"], ["ColumnEquipped", "Đang mặc"], ["ColumnSelected", "Đã chọn"], ["ColumnDelta", "Chênh lệch"]]:
			var label := popup.find_child(pair[0], true, false) as Label
			assert_not_null(label)
			if label != null:
				assert_eq(label.tr(label.text), pair[1])
	TranslationServer.set_locale(old_locale)


func test_weapon_to_armor_in_same_popup_clears_all_weapon_facts() -> void:
	# Real admitted armor in the isolated typed profile, not a mocked detail dictionary.
	var armor := V101ItemTemplate.new()
	armor.template_id = &"w12_fixture_chest"
	armor.slot_id = &"chest"
	armor.class_eligibility = [&"base"]
	armor.allowed_quality_ids = [&"silver"]
	armor.affix_pool_id = &"w12_fixture_armor"
	armor.main_roll_rules = [ItemRollRule.create(&"silver", &"", StatRegistry.PHYSICAL_DEF,
		StatRegistry.FLAT, 8, 8)]
	armor.affix_rules = [ItemRollRule.create(&"silver", &"fixture_hp", StatRegistry.MAX_HP,
		StatRegistry.FLAT, 4, 4), ItemRollRule.create(&"silver", &"fixture_def", StatRegistry.MAGIC_DEF,
		StatRegistry.FLAT, 2, 2)]
	_catalog[armor.template_id] = armor
	_store = ProfileSaveStore.create_v101(_catalog, ValidationResult.new(), DIR)
	var runtime := _runtime()
	var diag := ValidationResult.new()
	var profile := runtime.snapshot()
	var owner := V101ItemWireCodec.decode(profile, _catalog, diag)
	assert_not_null(owner, diag.summary())
	if owner == null:
		return
	var armor_id := StringName("item_%d" % owner.next_item_counter())
	var main: Array[ItemRolledValue] = [ItemRolledValue.create(&"", StatRegistry.PHYSICAL_DEF, StatRegistry.FLAT, 8)]
	var affixes: Array[ItemRolledValue] = [ItemRolledValue.create(&"fixture_hp", StatRegistry.MAX_HP, StatRegistry.FLAT, 4),
		ItemRolledValue.create(&"fixture_def", StatRegistry.MAGIC_DEF, StatRegistry.FLAT, 2)]
	owner = owner.stage_admit(&"char_1", armor.template_id, &"silver", main, affixes, diag)
	assert_not_null(owner, diag.summary())
	if owner == null:
		return
	profile.merge(V101ItemWireCodec.encode_item_fields(owner, diag), true)
	profile["characters"]["char_1"].merge(V101ItemWireCodec.encode_location(owner, &"char_1"), true)
	assert_true(_store.save_snapshot(SaveSnapshot.create(profile)).succeeded())
	runtime = _runtime()
	await _open(runtime)
	await _press("Item_item_1")
	await _press("Equip_item_1")
	var before := runtime.snapshot()
	var revision := runtime.revision()
	var hashes := _files()
	await _press("Item_item_2")
	var popup := _main.find_child("PackPopup", true, false) as Control
	assert_not_null(popup)
	if popup == null:
		return
	var passive := popup.find_child("PackWeaponPassive", true, false) as Label
	var kit := popup.find_child("WeaponKitRows", true, false) as Control
	assert_not_null(passive)
	assert_not_null(kit)
	if passive == null or kit == null:
		return
	assert_true(passive.is_visible_in_tree())
	assert_string_contains(passive.text, "Equipped family · Sword")
	assert_true(kit.is_visible_in_tree())
	await _press("Item_" + String(armor_id))
	assert_same(_main.find_child("PackPopup", true, false), popup, "Selection updates the same live inspector.")
	assert_eq(Pack.selection(popup)["selected"]["item_instance_id"], String(armor_id))
	assert_eq(Pack.selection(popup)["selected"]["slot_id"], "chest")
	assert_false(kit.is_visible_in_tree(), "Armor has no weapon kit.")
	assert_false(passive.is_visible_in_tree(), "Weapon family hint must not survive armor selection.")
	assert_eq(passive.text, "", "No previous weapon identity remains on armor.")
	await _press("Item_item_2")
	assert_true(kit.is_visible_in_tree(), "Weapon facts return on selecting a weapon again.")
	assert_true(passive.is_visible_in_tree())
	assert_string_contains(passive.text, "Equipped family · Sword")
	assert_eq(runtime.snapshot(), before)
	assert_eq(runtime.revision(), revision)
	assert_eq(_files(), hashes)


func test_removed_negative_legal_affix_is_not_a_strict_upgrade_or_same_stats() -> void:
	var rule := ItemRollRule.create(&"bronze", &"fixture_penalty", StatRegistry.PHYSICAL_DEF, StatRegistry.FLAT, -2, -2)
	var roll := ItemRolledValue.create(&"fixture_penalty", StatRegistry.PHYSICAL_DEF, StatRegistry.FLAT, -2)
	assert_true(rule.validate(&"fixture_penalty", "affix").is_valid())
	assert_true(rule.matches(&"bronze", roll))
	var selected := {"slot_id": "weapon", "item_instance_id": "item_3", "weapon_family": "sword",
		"main_rolls": [_roll(StatRegistry.PHYSICAL_ATK, StatRegistry.FLAT, 20)]}
	var equipped := selected.duplicate(true)
	equipped["item_instance_id"] = "item_1"
	equipped["affixes"] = [_roll(StatRegistry.PHYSICAL_DEF, StatRegistry.FLAT, -2, "fixture_penalty")]
	var rows := Pack.comparison_rows(selected, equipped)
	assert_eq(rows.size(), 2)
	assert_eq(rows[1]["delta"], 2)
	assert_false(Pack.is_upgrade(selected, equipped), "Canonical dominance only credits selected authored keys.")
	var popup := await _mount_compare(selected, equipped)
	var verdict := _visible_fact(popup, "ItemVerdict").to_lower()
	assert_false(verdict.contains("upgrade"))
	assert_false(verdict.contains("same stats"), "Removed penalty is a real change, not identical statistics.")
	assert_false(verdict.strip_edges().is_empty())


func test_first_weapon_inspection_does_not_invent_a_previous_family() -> void:
	var runtime := _runtime()
	await _open(runtime)
	var before := runtime.snapshot()
	var hashes := _files()
	var revision := runtime.revision()
	await _press("Item_item_1")
	var popup := _main.find_child("PackPopup", true, false) as Control
	assert_not_null(popup)
	if popup == null:
		return
	assert_true(Pack.selection(popup)["equipped"].is_empty())
	var family := popup.find_child("PackWeaponFamilyChange", true, false) as Label
	assert_not_null(family)
	if family != null:
		assert_false(family.is_visible_in_tree(), "First equip does not change a prior weapon family.")
		assert_eq(family.text, "")
	assert_string_contains(_visible_fact(popup, "WeaponNormal"), "Sword normal attack")
	assert_string_contains(_visible_fact(popup, "WeaponActive"), "Selected:")
	assert_false(_visible_fact(popup, "WeaponActive").contains("Equipped:"))
	assert_eq(runtime.snapshot(), before)
	assert_eq(runtime.revision(), revision)
	assert_eq(_files(), hashes)


func test_authored_t1_affix_roll_paints_localized_name_once_and_retains_exact_id() -> void:
	var diagnostics := ValidationResult.new()
	var ring: V101ItemTemplate
	for item: V101ItemTemplate in V101W2WearableContent.compile(diagnostics):
		if item.slot_id == &"ring":
			ring = item
	assert_true(diagnostics.is_valid(), diagnostics.summary())
	assert_not_null(ring)
	if ring == null:
		return
	_catalog[ring.template_id] = ring
	_store = ProfileSaveStore.create_v101(_catalog, diagnostics, DIR)
	var runtime := _runtime()
	var profile := runtime.snapshot()
	var owner := V101ItemWireCodec.decode(profile, _catalog, diagnostics)
	assert_not_null(owner, diagnostics.summary())
	if owner == null:
		return
	var worn_id := StringName("item_%d" % owner.next_item_counter())
	var mains: Array[ItemRolledValue] = [ItemRolledValue.create(&"", StatRegistry.PHYSICAL_ATK, StatRegistry.FLAT, 4),
		ItemRolledValue.create(&"", StatRegistry.MAGIC_ATK, StatRegistry.FLAT, 4)]
	var affixes: Array[ItemRolledValue] = [ItemRolledValue.create(&"might", StatRegistry.PHYSICAL_ATK, StatRegistry.FLAT, 2)]
	owner = owner.stage_admit(&"char_1", ring.template_id, &"silver", mains, affixes, diagnostics)
	assert_not_null(owner, diagnostics.summary())
	if owner == null:
		return
	var id := StringName("item_%d" % owner.next_item_counter())
	owner = owner.stage_admit(&"char_1", ring.template_id, &"silver", mains, affixes, diagnostics)
	assert_not_null(owner, diagnostics.summary())
	if owner == null:
		return
	profile.merge(V101ItemWireCodec.encode_item_fields(owner, diagnostics), true)
	profile["characters"]["char_1"].merge(V101ItemWireCodec.encode_location(owner, &"char_1"), true)
	assert_true(_store.save_snapshot(SaveSnapshot.create(profile)).succeeded())
	runtime = _runtime()
	await _open(runtime)
	await _press("Item_" + String(worn_id))
	await _press("Equip_" + String(worn_id))
	await _press("Item_item_1")
	await _press("Equip_item_1")
	var before := runtime.snapshot()
	var bytes := _files()
	var rev := runtime.revision()
	await _press("Item_" + String(id))
	await _press("PackShowRolls")
	var popup := _main.find_child("PackPopup", true, false) as Control
	var roll_column := popup.find_child("SelectedItemRolls", true, false) as Pack.RollColumn
	assert_not_null(roll_column)
	if roll_column == null:
		return
	assert_true(roll_column.is_visible_in_tree(), "Actual selected Rolls list is painted.")
	assert_true(Pack.selection(popup)["selected"]["affixes"][0]["affix_id"] == "might")
	var old_locale := TranslationServer.get_locale()
	for locale: int in [0, 1]:
		preload("res://game/presentation/ui/shared/vietnamese.gd").apply(locale)
		await wait_process_frames(2)
		var painted := roll_column.row_line(2)
		assert_string_contains(painted, "Might" if locale == 0 else "Sức mạnh")
		assert_string_contains(painted, "Physical Atk" if locale == 0 else "Công vật lý")
		assert_string_contains(painted, "+2")
		assert_false(painted.contains(" · might"), "Raw ID is not a second painted identity.")
		assert_eq(painted.count("Might" if locale == 0 else "Sức mạnh"), 1)
		assert_string_contains(roll_column.tooltip_text, "might")
	TranslationServer.set_locale(old_locale)
	await _press("Item_item_2")
	await _press("PackShowRolls")
	popup = _main.find_child("PackPopup", true, false) as Control
	roll_column = popup.find_child("EquippedItemRolls", true, false) as Pack.RollColumn
	assert_not_null(roll_column)
	if roll_column != null:
		assert_true(roll_column.is_visible_in_tree())
		for locale: int in [0, 1]:
			preload("res://game/presentation/ui/shared/vietnamese.gd").apply(locale)
			await wait_process_frames(2)
			var starter := roll_column.row_line(1)
			assert_string_contains(starter, "Starter Hp" if locale == 0 else "Sinh lực khởi đầu")
			assert_string_contains(starter, "+4")
			assert_false(starter.contains("starter_hp"))
			assert_string_contains(roll_column.tooltip_text, "starter_hp")
	TranslationServer.set_locale(old_locale)
	assert_eq(runtime.snapshot(), before)
	assert_eq(runtime.revision(), rev)
	assert_eq(_files(), bytes)

func test_transfer_keeps_exact_selected_identity_and_refusal() -> void:
	var runtime := _with_extra_wands(24)
	await _open(runtime)
	for slot: StringName in V101ItemTemplate.SLOT_ORDER:
		var cell := _main.find_child("Slot_%s" % slot, true, false) as Button
		assert_not_null(cell, "Existing equipped slot: %s" % slot)
	var game: MvpGame = _main.get("_game")
	var before := runtime.snapshot()
	var hashes := _files()
	var revision := runtime.revision()
	await _press("Item_item_2")
	var store := _main.find_child("Deposit_item_2", true, false) as Button
	assert_not_null(store)
	if store == null:
		return
	assert_true(store.disabled)
	assert_string_contains(store.tooltip_text.to_lower(), "stash is full")
	assert_false(game.transfer_stash(&"item_2", true, revision).accepted)
	assert_eq(runtime.snapshot(), before)
	assert_eq(runtime.revision(), revision)
	assert_eq(_files(), hashes)
	await _push_key(KEY_ESCAPE)
	await _press("StashTab")
	await _press("StashItem_item_3")
	await _press("Withdraw_item_3")
	await wait_process_frames(3)
	var popup := _main.find_child("PackPopup", true, false) as Control
	assert_eq(Pack.focus_anchor(popup).get("active_tab"), "pack")
	assert_eq(Pack.focus_anchor(popup).get("pinned_id"), "item_3")
	assert_eq(runtime.snapshot().item_instances.item_3, before.item_instances.item_3)
	assert_true(runtime.inventory_ids().has(&"item_3"))
	assert_false(runtime.stash_ids().has(&"item_3"))
	var after_transfer := _files()
	await _push_key(KEY_ESCAPE)
	assert_same(get_viewport().gui_get_focus_owner(), _main.find_child("Item_item_3", true, false))
	await _push_key(KEY_ESCAPE)
	assert_same(get_viewport().gui_get_focus_owner(), _main.find_child("MenuInventory", true, false))
	assert_eq(_files(), after_transfer, "Back is read-only on both levels.")


func test_full_pack_take_refusal_preserves_exact_instance_revision_and_bytes() -> void:
	var runtime := _with_extra_wands(1, 48)
	await _open(runtime)
	assert_eq(runtime.inventory_ids().size(), 50)
	assert_eq(runtime.stash_ids(), [&"item_3"])
	var hashes := _files()
	var snapshot := runtime.snapshot()
	var revision := runtime.revision()
	await _press("StashTab")
	await _press("StashItem_item_3")
	var take := _main.find_child("Withdraw_item_3", true, false) as Button
	assert_not_null(take)
	if take == null:
		return
	assert_true(take.disabled)
	assert_string_contains(take.tooltip_text.to_lower(), "pack")
	assert_string_contains(take.tooltip_text.to_lower(), "full")
	var game: MvpGame = _main.get("_game")
	assert_false(game.transfer_stash(&"item_3", false, revision).accepted)
	assert_eq(runtime.snapshot(), snapshot)
	assert_eq(runtime.revision(), revision)
	assert_eq(_files(), hashes)


## The native pinned comparison showed a two-digit score breaking at every character.
## Assert the rendered Label's own font width and line count, not just source text.
func _assert_score_metric_geometry(popup: Control, expected: int, tag: String) -> void:
	var view: Pack.View = popup.get_meta("pack_view")
	var number := view.score_value
	var delta := view.score_delta
	assert_not_null(number, tag)
	assert_not_null(delta, tag)
	if number == null or delta == null:
		return
	assert_true(number.is_visible_in_tree(), tag)
	assert_eq(number.text, str(expected), tag)
	assert_eq(number.get_theme_font_size("font_size"), VoidTokens.FONT_ITEM_SCORE, tag)
	assert_eq(number.get_line_count(), 1, "One uninterrupted numeric metric: " + tag)
	var font := number.get_theme_font("font")
	var text_width := font.get_string_size(number.text, HORIZONTAL_ALIGNMENT_LEFT, -1,
		number.get_theme_font_size("font_size")).x
	assert_gte(number.size.x + 0.5, text_width, "Score's actual available width must fit all digits: " + tag)
	assert_false(number.get_global_rect().intersects(delta.get_global_rect()),
		"The numeric score cannot consume the equipped-score caption: " + tag)
	assert_true(view.score_box.get_global_rect().grow(1.0).encloses(number.get_global_rect()), tag)
	assert_true(view.score_box.get_global_rect().grow(1.0).encloses(delta.get_global_rect()), tag)
	assert_false(view.compare_scroll.get_global_rect().intersects(view.action_row.get_global_rect()), tag)
	assert_true(view.item_card.get_global_rect().grow(1.0).encloses(view.action_row.get_global_rect()), tag)


func test_score_metric_never_wraps_or_overlaps_summary_in_real_comparison() -> void:
	var runtime := _with_extra_wands(0)
	var diag := ValidationResult.new()
	assert_true(runtime.menu_loadout(&"equip", &"item_2", runtime.revision(), true, diag), diag.summary())
	var selected := runtime.inspect_item(&"item_3", &"char_1", true)
	var quote := runtime.gear_quote(&"item_3")
	assert_eq(quote.score, 33)
	assert_eq(quote.equipped_score, 20)
	var before := runtime.snapshot()
	var revision := runtime.revision()
	var hashes := _files()
	var old_locale := TranslationServer.get_locale()
	for dims: Vector2i in [Vector2i(1920, 1080), Vector2i(1280, 720)]:
		for locale: int in [0, 1]:
			preload("res://game/presentation/ui/shared/vietnamese.gd").apply(locale)
			var popup := await _mount_compare(selected.selected, selected.equipped, quote, dims)
			var tag := "%s locale=%d actual" % [dims, locale]
			_assert_score_metric_geometry(popup, int(quote.score), tag)
			var view: Pack.View = popup.get_meta("pack_view")
			assert_eq(view.current_selection.selected.item_instance_id, "item_3")
			assert_eq(view.current_selection.equipped.item_instance_id, "item_2")
			# Stress only the detached presentation seam with a four-digit quote;
			# this is layout-boundary data, not an authored item or gameplay claim.
			var boundary := quote.duplicate(true)
			boundary.score = 1234
			view.present({"selected": selected.selected, "equipped": selected.equipped,
				"gear_quote": boundary})
			view.selected_header.configure("Cinderforged Sword of the Northern Watch", 0,
				"SELECTED", "Cinderforged Sword of the Northern Watch", "Gold · Tier II", Color.WHITE, [])
			await wait_process_frames(4)
			_assert_score_metric_geometry(popup, 1234, "%s four-digit long-name" % tag)
			assert_gte(view.selected_header.size.y + 1.0, view.selected_header.header_height(), tag)
			var header := view.selected_header
			var font := header.get_theme_font("font", "Label")
			for name: String in ["Cinderforged Sword", "Cinderforged Hammer"]:
				header.configure(name, 0, "SELECTED", name, "Gold · Tier II", Color.WHITE, [])
				await wait_process_frames(3)
				assert_eq(header.title_px, VoidTokens.FONT_ITEM_NAME)
				for word: String in String(header.tr(header.title)).split(" ", false):
					assert_gte(header._header_room() + 0.5,
						font.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, header.title_px).x,
						"Whole authored words fit at the actual item-name token: " + tag)
				assert_gte(header.size.y + 1.0, header.header_height(), tag)
	TranslationServer.set_locale(old_locale)
	assert_eq(runtime.snapshot(), before)
	assert_eq(runtime.revision(), revision)
	assert_eq(_files(), hashes)

func test_tradeoff_first_row_fits_and_loss_remains_reachable_at_both_sizes() -> void:
	var selected := {"slot_id": "weapon", "item_instance_id": "item_3", "weapon_family": "sword",
		"main_rolls": [_roll(StatRegistry.PHYSICAL_ATK, StatRegistry.FLAT, 44)]}
	var equipped := {"slot_id": "weapon", "item_instance_id": "item_1", "weapon_family": "sword",
		"main_rolls": [_roll(StatRegistry.PHYSICAL_ATK, StatRegistry.FLAT, 23), _roll(StatRegistry.PHYSICAL_DEF, StatRegistry.FLAT, 1)]}
	var quote := {"id": "item_3", "level": 0, "cap": 8, "locked": false,
		"reason": "", "score": 44, "equipped_score": 24}
	var old_locale := TranslationServer.get_locale()
	for dims: Vector2i in [Vector2i(1920, 1080), Vector2i(1280, 720)]:
		for locale: int in [0, 1]:
			preload("res://game/presentation/ui/shared/vietnamese.gd").apply(locale)
			var popup := await _mount_compare(selected, equipped, quote, dims, true)
			var view: Pack.View = popup.get_meta("pack_view")
			var scroll := view.compare_scroll
			var first := view.changes.get_child(0) as Control
			var loss := view.changes.get_child(1) as Control
			assert_true(view.changes.is_visible_in_tree())
			assert_eq(view.changes.get_child_count(), 2)
			# At least the complete first comparison row must fit, not just a clipped fragment.
			assert_true(scroll.get_global_rect().grow(1.0).encloses(first.get_global_rect()),
				"Compact summary leaves the full first stat row visible: %s/%d %s vs %s" % [dims, locale, first.get_global_rect(), scroll.get_global_rect()])
			var fixed := view.action_row.get_global_rect()
			if not scroll.get_global_rect().grow(1.0).encloses(loss.get_global_rect()):
				scroll.ensure_control_visible(loss)
				await wait_process_frames(3)
				assert_gt(scroll.scroll_vertical, 0, "Further real loss row can be scrolled into view.")
			assert_true(scroll.get_global_rect().grow(1.0).encloses(loss.get_global_rect()))
			assert_eq(view.action_row.get_global_rect(), fixed)
			assert_eq((loss.find_child("StatDelta", true, false) as Label).text, "-1")
	TranslationServer.set_locale(old_locale)
