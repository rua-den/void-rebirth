extends GutTest
## B02: exact item comparison on the real typed Pack/Stash, without a save.
const MAIN := preload("res://game/presentation/mvp/mvp_main.tscn")
const Fixture = preload("res://tests/support/v101_mvp_scene_fixture.gd")
const Pack = preload("res://game/presentation/screens/inventory/pack_popup.gd")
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


func _with_extra_wands(stash_count: int) -> V101ProfileRuntime:
	var runtime := _runtime()
	var diag := ValidationResult.new()
	var profile := runtime.snapshot()
	var owner := V101ItemWireCodec.decode(profile, _catalog, diag)
	assert_not_null(owner, diag.summary())
	if owner == null:
		return runtime
	var rolls := V101W1BattleContent.starter_main_rolls(&"wand")
	rolls[0].value = 33
	for index: int in maxi(1, stash_count):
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
