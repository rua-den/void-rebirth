extends GutTest
## Exercise the real V2 menu and active Pack on a suite-owned profile.
const PackPopupPlan := preload("res://tests/support/pack_popup_plan.gd")
const PackPopup := preload("res://game/presentation/screens/inventory/pack_popup.gd")
const MAIN := preload("res://game/presentation/mvp/mvp_main.tscn")
const Fixture = preload("res://tests/support/v101_mvp_scene_fixture.gd")
const DIRECTORY := "user://saves_v101/w2_pack_recovery_test/"
var _quit_policy: bool
var _main: Control

func before_each() -> void:
	_quit_policy = get_tree().auto_accept_quit
	DirAccess.make_dir_recursive_absolute(DIRECTORY)
	for file: String in DirAccess.get_files_at(DIRECTORY):
		DirAccess.remove_absolute(DIRECTORY + file)

func after_each() -> void:
	if is_instance_valid(_main):
		_main.free()
	get_tree().auto_accept_quit = _quit_policy
	for file: String in DirAccess.get_files_at(DIRECTORY):
		DirAccess.remove_absolute(DIRECTORY + file)
	DirAccess.remove_absolute(DIRECTORY)

func _store() -> ProfileSaveStore:
	var diag := ValidationResult.new()
	var store := ProfileSaveStore.create_v101(V101W1BattleContent.item_catalog(), diag, DIRECTORY)
	assert_not_null(store, diag.summary())
	return store

func _runtime(store: ProfileSaveStore) -> V101ProfileRuntime:
	var diag := ValidationResult.new()
	var catalog := V101W1BattleContent.item_catalog()
	var pilot := V101ConquestRewards.create_representative_pilot(catalog, diag)
	assert_not_null(pilot, diag.summary())
	var runtime := V101ProfileRuntime.create(store, catalog, diag, pilot)
	assert_not_null(runtime, diag.summary())
	assert_true(runtime.initialize(539316520).has_profile())
	return runtime

func _open(runtime: V101ProfileRuntime, store: ProfileSaveStore) -> Control:
	var main := MAIN.instantiate() as Control
	main.set_script(Fixture)
	assert_eq(runtime.bound_store(), store)
	assert_true(bool(main.call("inject_fixture", null, runtime)))
	add_child(main)
	_main = main
	return main

func _button(main: Control, name: String) -> Button:
	var node := main.find_child(name, true, false) as Button
	assert_not_null(node, name)
	return node

## The typed Pack is a modal: item actions belong to the selected cell, and Close replaces the chest.
func _click(main: Control, name: String) -> void:
	var plan := PackPopupPlan.click_plan(main, name)
	if name.begins_with("Deposit_") or name.begins_with("Withdraw_"):
		var popup := main.find_child("PackPopup", true, false) as Control
		if popup != null:
			var item_id := name.trim_prefix("Deposit_").trim_prefix("Withdraw_")
			var anchor := PackPopup.focus_anchor(popup)
			plan.clear()
			var stash_action := name.begins_with("Withdraw_")
			var tab := popup.find_child("StashTab" if stash_action else "BagTab", true, false) as Button
			var changed_tab := tab != null and not tab.button_pressed
			if changed_tab:
				plan.append(String(tab.name))
			if changed_tab or anchor.get("pinned_id", "") != item_id:
				plan.append(("StashItem_" if stash_action else "Item_") + item_id)
			var more := popup.find_child("MoreActions", true, false) as Button
			if more != null and more.text == "More":
				plan.append("MoreActions")
			plan.append(name)
	for step: String in plan:
		await _click_step(main, step)


func _click_step(main: Control, name: String) -> void:
	# The rows are scrollable and the actual guard lives in the callback. Test
	# the registered UI signal, including disabled state, without bypassing it.
	var button := _button(main, name)
	if button != null:
		assert_false(button.disabled, name)
		if not button.disabled:
			button.pressed.emit()
	await get_tree().process_frame

func _fill_with_equipped_sword(store: ProfileSaveStore,
		target_count: int = V101ProfileItems.PACK_CAPACITY) -> V101ProfileRuntime:
	var runtime := _runtime(store)
	var diag := ValidationResult.new()
	assert_true(runtime.menu_loadout(&"equip", &"item_1", runtime.revision(), true, diag), diag.summary())
	var profile := runtime.snapshot()
	var catalog := V101W1BattleContent.item_catalog()
	var items := V101ItemWireCodec.decode(profile, catalog, diag)
	assert_not_null(items, diag.summary())
	if items == null:
		return runtime
	while items.inventory(&"char_1").size() < target_count:
		items = items.stage_admit(&"char_1", &"w1_starter_wand", &"bronze",
			V101W1BattleContent.starter_main_rolls(&"wand"),
			V101W1BattleContent.starter_affix_rolls(), diag)
		assert_not_null(items, diag.summary())
		if items == null:
			return runtime
	profile.merge(V101ItemWireCodec.encode_item_fields(items, diag), true)
	profile["characters"]["char_1"].merge(V101ItemWireCodec.encode_location(items, &"char_1"), true)
	assert_true(store.save_snapshot(SaveSnapshot.create(profile)).succeeded())
	return _runtime(store)

func _assert_copy_identity(main: Control, row_name: String, expected: String) -> void:
	var row := main.find_child(row_name, true, false) as Control
	assert_not_null(row, row_name)
	if row == null:
		return
	assert_eq(row.get_meta("item_id"), expected)
	assert_null(row.find_child("ItemCopyNumber", true, false))
	assert_false(row.tooltip_text.contains("#"))
	assert_true(row.is_visible_in_tree(), "The correct item remains visible after transfer and reload.")


func _save_hashes() -> Dictionary:
	var out := {}
	for name: String in [ProfileSaveStore.FILE_NAME, ProfileSaveStore.BACKUP_NAME]:
		var path := DIRECTORY + name
		if FileAccess.file_exists(path):
			out[name] = FileAccess.get_sha256(path)
	return out


func test_full_pack_can_store_and_take_same_instance_in_actual_safe_menu() -> void:
	var store := _store()
	var runtime := _fill_with_equipped_sword(store)
	var main := _open(runtime, store)
	await get_tree().process_frame
	assert_eq(runtime.inventory_ids().size(), 50)
	var before: Dictionary = runtime.snapshot()["item_instances"]["item_2"].duplicate(true)
	await _click(main, "MenuInventory")
	assert_not_null(main.find_child("SharedStashHeading", true, false))
	_assert_copy_identity(main, "Item_item_2", "item_2")
	_assert_copy_identity(main, "Item_item_3", "item_3")
	var hint := main.find_child("TypedPackCapacityHint", true, false)
	assert_not_null(hint)
	if hint != null:
		assert_string_contains((hint as Control).tooltip_text, "Store an item in Shared Stash")
	await _click(main, "Item_item_3")  # Item actions belong to the selected cell.
	var stale := _button(main, "Deposit_item_3").pressed.get_connections()[0]["callable"] as Callable
	var original_graph := runtime.snapshot().duplicate(true)
	var original_hashes := _save_hashes()
	assert_eq(original_hashes.size(), 2, "Both recoverable copies exist before the injected fault.")
	store.fault_hook = func(phase: String) -> bool: return phase == "after_temp_verify"
	await _click(main, "Deposit_item_2")
	assert_eq(runtime.snapshot(), original_graph)
	assert_eq(_save_hashes(), original_hashes, "Failed stash write preserves the recoverable bytes.")
	assert_not_null(main.find_child("Item_item_2", true, false))
	assert_null(main.find_child("StashItem_item_2", true, false))
	store.fault_hook = Callable()
	await _click(main, "Deposit_item_2")
	assert_eq(runtime.inventory_ids().size(), 49)
	assert_eq(runtime.stash_ids(), [&"item_2"])
	var stored_popup := main.find_child("PackPopup", true, false) as Control
	var stored_anchor := PackPopup.focus_anchor(stored_popup)
	assert_eq(stored_anchor["active_tab"], "stash", "Store follows the same pinned ID into Stash.")
	assert_eq(stored_anchor["pinned_id"], "item_2")
	await _click(main, "StashTab")
	_assert_copy_identity(main, "StashItem_item_2", "item_2")
	await _click(main, "BagTab")
	_assert_copy_identity(main, "Item_item_3", "item_3")
	assert_eq(runtime.snapshot()["item_instances"]["item_2"], before)
	assert_null(main.find_child("NewLoot_item_2", true, false))
	var persisted := runtime.snapshot().duplicate(true)
	var revision := runtime.revision()
	stale.call()
	assert_eq(runtime.revision(), revision, "An older UI callback may not store another item.")
	assert_eq(runtime.snapshot(), persisted)
	assert_eq(_runtime(store).snapshot(), persisted, "Cold runtime must restore the exact instance and rolls.")
	await _click(main, "Withdraw_item_2")
	assert_eq(runtime.inventory_ids().size(), 50)
	assert_true(runtime.stash_ids().is_empty())
	assert_eq(runtime.snapshot()["item_instances"]["item_2"], before)
	var taken_popup := main.find_child("PackPopup", true, false) as Control
	var taken_anchor := PackPopup.focus_anchor(taken_popup)
	assert_eq(taken_anchor["active_tab"], "pack", "Take follows the same pinned ID into Bag.")
	assert_eq(taken_anchor["pinned_id"], "item_2")
	assert_null(main.find_child("NewLoot_item_2", true, false), "Withdrawal is not a new drop.")
	assert_eq(_runtime(store).snapshot(), runtime.snapshot())
	main.free()
	var reopened := _open(_runtime(store), store)
	await get_tree().process_frame
	await _click(reopened, "MenuInventory")
	assert_true(reopened.find_child("StashGrid", true, false) != null)
	assert_null(reopened.find_child("StashItem_item_2", true, false), "The withdrawn copy restored in Bag.")
	_assert_copy_identity(reopened, "Item_item_2", "item_2")
	_assert_copy_identity(reopened, "Item_item_3", "item_3")
	assert_null(reopened.find_child("NewLoot_item_2", true, false))

func test_actual_admitted_reward_badges_only_its_instance_in_live_pack() -> void:
	var store := _store()
	var runtime := _runtime(store)
	var main := _open(runtime, store)
	await get_tree().process_frame
	await _click(main, "MenuInventory")
	await _click(main, "Equip_item_1")
	await _click(main, "StartRun")
	var game: MvpGame = main.get("_game")
	game.clock().set_process(false)
	var events: Array[Dictionary] = []
	game.event_published.connect(func(row: Dictionary):
		if row.get("type") == "enemy_reward":
			events.append(row))
	for ignored in 2000:
		if game.step() == null:
			break
		if not events.is_empty():
			break
	assert_eq(events.size(), 1, "Expected the first actual natural reward.")
	if events.is_empty():
		return
	assert_eq(events[0]["loot_status"], LootDelivery.STATUS_ADMITTED)
	var id := String(events[0].get("loot_item_instance_id", ""))
	assert_eq(id, "item_3", "Receipt identifies the admitted copy, not the existing starter.")
	assert_has(runtime.inventory_ids(), StringName(id))
	await _click(main, "CombatInventory")
	assert_not_null(main.find_child("NewLoot_" + id, true, false))
	assert_null(main.find_child("NewLoot_item_2", true, false))
	assert_null(main.find_child("SharedStashHeading", true, false))
	assert_null(main.find_child("Deposit_" + id, true, false))
	assert_null(main.find_child("Withdraw_item_2", true, false))
	var prior := runtime.snapshot().duplicate(true)
	var illegal := game.transfer_stash(StringName(id), true, runtime.revision())
	assert_false(illegal.accepted)
	assert_eq(runtime.snapshot(), prior, "The facade must still reject active stash transfer.")
	await _click(main, "ReturnToMenu")
	await _click(main, "MenuInventory")
	assert_not_null(main.find_child("NewLoot_" + id, true, false), "The earned cue remains visible after Return.")
	await _click(main, "Deposit_" + id)
	assert_has(runtime.stash_ids(), StringName(id))
	await _click(main, "Withdraw_" + id)
	assert_null(main.find_child("NewLoot_" + id, true, false), "Reappearing from Stash is not a new drop.")


func test_actual_loot_admits_exact_copy_into_thirtieth_slot() -> void:
	var store := _store()
	var runtime := _fill_with_equipped_sword(store, 49)
	var before := runtime.snapshot()
	var main := _open(runtime, store)
	await get_tree().process_frame
	assert_eq(runtime.inventory_ids().size(), 49)
	await _click(main, "StartRun")
	var game: MvpGame = main.get("_game")
	game.clock().set_process(false)
	var events: Array[Dictionary] = []
	game.event_published.connect(func(row: Dictionary):
		if row.get("type") == "enemy_reward":
			events.append(row))
	for ignored in 2000:
		if not events.is_empty() or game.step() == null:
			break
	assert_eq(events.size(), 1, "Expected the deterministic first admitted drop.")
	if events.is_empty():
		return
	var admitted := String(events[0].get("loot_item_instance_id", ""))
	assert_eq(events[0]["loot_status"], LootDelivery.STATUS_ADMITTED)
	assert_eq(admitted, "item_%d" % before["next_item_counter"])
	assert_eq(runtime.inventory_ids().size(), 50)
	assert_eq(String(runtime.inventory_ids().back()), admitted)
	assert_eq(runtime.snapshot()["next_item_counter"], before["next_item_counter"] + 1)
	await _click(main, "CombatInventory")
	var cap := main.find_child("CapacityChip", true, false)
	assert_not_null(cap)
	if cap != null:
		assert_eq((cap.get_child(0) as Label).text, "50 / 50")
	assert_not_null(main.find_child("NewLoot_" + admitted, true, false))
	var opens := _button(main, "CombatInventory")
	if opens != null:
		assert_string_contains(opens.text, "50 / 50")
