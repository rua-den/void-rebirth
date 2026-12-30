extends GutTest
## The real F5 main scene with the approved reward argument and a disposable save.
## Fixture code sets starting ownership only. Storage uses the real menu controls,
## and loot tests kill the first foe by ordinary automatic combat.

const MAIN := preload("res://game/presentation/mvp/mvp_main.tscn")
const REFRESHED_ICON_PINS := {
	&"w2_trial_v2_dagger": ["res://assets/characters/equipment/w2_refresh/shadow_dagger_r03_icon.png",
		"561b629163d162e6fde22ed8e453a8bd00d3c1879e0d0cf5f0aa3b04b31e8fae"],
	&"w2_trial_v2_slingshot": ["res://assets/characters/equipment/w2_refresh/wooden_slingshot_r02_icon.png",
		"3b839d1e620ba59b117fdd92541c415ff1756c313d2b83cf36cec223bf066881"],
	&"w2_trial_v2_sword": ["res://assets/characters/equipment/w2_refresh/sunedge_r03_icon.png",
		"54c63f359d656d655370232464133bd2d96b66a78d63229daba4449d1fdd5179"],
	&"w2_trial_v2_wand": ["res://assets/characters/equipment/w2_refresh/emberwood_r03_icon.png",
		"645c0d2e1050f21a7d6ef5b068a2929009d53fab98cd4969d0c50122f2657dd9"],
	&"w2_trial_v2_gloves": ["res://assets/characters/equipment/w2_refresh/emberguard_gauntlets_r04_icon.png",
		"114df87c5fb909fb3331678088e9e3dbc4d8d722a4e8a3d4aefea6f27d15e787"],
}
const SlotLayout := preload("res://game/presentation/screens/inventory/pack_slot_layout.gd")
const PackPopupPlan := preload("res://tests/support/pack_popup_plan.gd")
const PackPopup := preload("res://game/presentation/screens/inventory/pack_popup.gd")
const W2 := V101W2PlaytestPolicy.REWARD_SAVE_DIRECTORY
const SIBLINGS := ["user://saves/", ProfileSaveStore.V101_DIRECTORY, V101W2PlaytestPolicy.SAVE_DIRECTORY]
const DESIGN := Vector2i(1920, 1080)

var _view: SubViewport
var _main: Control
var _game: MvpGame
var _runtime: V101ProfileRuntime
var _owns_save := false
var _quit_policy := true


class ArgsMain extends "res://game/presentation/mvp/mvp_main.gd":
	var user_args: PackedStringArray
	func _launch_user_args() -> PackedStringArray:
		return user_args


func _boot(size: Vector2i) -> bool:
	var name := String(ProjectSettings.get_setting("application/config/custom_user_dir_name", ""))
	var suffix := name.trim_prefix("void-rebirth-test-")
	var actual := ProjectSettings.globalize_path("user://").simplify_path().replace("\\", "/").trim_suffix("/")
	var expected := OS.get_environment("VOID_BOOTSTRAP_ISOLATED_USER").simplify_path().replace("\\", "/").trim_suffix("/")
	var safe := bool(ProjectSettings.get_setting("application/config/use_custom_user_dir", false)) \
		and name.begins_with("void-rebirth-test-") and suffix.length() == 12 \
		and suffix.is_valid_hex_number() and expected.is_absolute_path() \
		and actual == expected and actual.get_file() == name
	assert_true(safe, "Refuse all writes outside an isolated bootstrap user root.")
	if not safe:
		return false
	for directory: String in SIBLINGS + [W2]:
		var empty := not DirAccess.dir_exists_absolute(directory) or DirAccess.get_files_at(directory).is_empty()
		assert_true(empty, directory)
		if not empty:
			return false
	# Layout is an isolated UI preference, separate from profile/backup save data.
	if FileAccess.file_exists(SlotLayout.PATH):
		assert_eq(DirAccess.remove_absolute(SlotLayout.PATH), OK)
	_quit_policy = get_tree().auto_accept_quit
	_owns_save = true
	_view = SubViewport.new()
	_view.size = size
	_view.size_2d_override = DESIGN
	_view.size_2d_override_stretch = true
	add_child(_view)
	return await _mount()


func after_each() -> void:
	if is_instance_valid(_view):
		_view.free()
	_view = null
	if not _owns_save:
		return
	for file: String in [ProfileSaveStore.FILE_NAME, ProfileSaveStore.BACKUP_NAME, ProfileSaveStore.TEMP_NAME]:
		if FileAccess.file_exists(W2 + file):
			DirAccess.remove_absolute(W2 + file)
	get_tree().auto_accept_quit = _quit_policy
	_owns_save = false


func _mount() -> bool:
	assert_eq(ProjectSettings.get_setting("application/run/main_scene"), MAIN.resource_path)
	var editor_args := String(ProjectSettings.get_setting("editor/run/main_run_args", "")).split(" ", false)
	var separator := editor_args.find("--")
	assert_gt(separator, 0)
	if separator < 0:
		return false
	var args := editor_args.slice(separator + 1)
	assert_eq(args, PackedStringArray([V101W2PlaytestPolicy.REWARD_LAUNCH_FLAG]))
	_main = MAIN.instantiate() as Control
	_main.set_script(ArgsMain)
	_main.set("user_args", args)
	_view.add_child(_main)
	await _settle()
	_game = _main.get("_game")
	_runtime = _main.get("v101_profile_runtime")
	assert_not_null(_game)
	assert_not_null(_runtime)
	if _game == null or _runtime == null:
		return false
	assert_true(_runtime.uses_w2_reward_playtest())
	assert_eq(_game.profile_store.save_directory, W2)
	assert_eq(_main.get_viewport_rect().size, Vector2(DESIGN))
	assert_eq(_view.get_stretch_transform() * Vector2(DESIGN), Vector2(_view.size))
	return true


func _reopen() -> bool:
	_main.set("_quit_checkpointed", true)
	_main.queue_free()
	await _settle()
	return await _mount()


func _settle() -> void:
	await get_tree().process_frame
	await get_tree().process_frame


func _control(node_name: String, root: Node = null) -> Control:
	for node: Node in (root if root != null else _main).find_children(node_name, "Control", true, false):
		if not node.is_queued_for_deletion() and (root != null or (node as Control).is_visible_in_tree()):
			return node as Control
	return null


func _button(node_name: String) -> Button:
	var button := _control(node_name) as Button
	assert_not_null(button, node_name)
	if button == null:
		return null
	var ancestor := button.get_parent()
	while is_instance_valid(ancestor) and ancestor != _main:
		if ancestor is ScrollContainer:
			(ancestor as ScrollContainer).ensure_control_visible(button)
			await _settle()
		ancestor = ancestor.get_parent()
	var point := button.get_global_rect().get_center()
	var visible := _main.get_viewport_rect().has_point(point)
	assert_true(visible, "%s at %s in visible canvas %s" % [node_name, point, _main.get_viewport_rect()])
	ancestor = button.get_parent()
	while is_instance_valid(ancestor) and ancestor != _main:
		if ancestor is ScrollContainer:
			var in_scroll := (ancestor as ScrollContainer).get_global_rect().has_point(point)
			assert_true(in_scroll, "%s inside clipping bounds of %s" % [node_name, ancestor.name])
			visible = visible and in_scroll
		ancestor = ancestor.get_parent()
	# Native windows cannot supply an off-canvas mouse event. Do not let the
	# headless SubViewport accept one and falsely pass the real menu scenario.
	return button if visible else null


## The typed Pack is a modal: item actions belong to the selected cell, and Close replaces the chest.
func _click(node_name: String, disabled: bool = false) -> void:
	if node_name.begins_with("Deposit_") or node_name.begins_with("Withdraw_"):
		var popup := _control("PackPopup")
		if popup != null:
			var item_id := node_name.trim_prefix("Deposit_").trim_prefix("Withdraw_")
			var stash_action := node_name.begins_with("Withdraw_")
			var tab := popup.find_child("StashTab" if stash_action else "BagTab", true, false) as Button
			if tab != null and not tab.button_pressed:
				await _click_step(String(tab.name))
			var pinned := String(PackPopup.focus_anchor(_control("PackPopup")).get("pinned_id", ""))
			if pinned != item_id:
				if not pinned.is_empty():
					await _key(KEY_ESCAPE)
				await _click_step(("StashItem_" if stash_action else "Item_") + item_id)
			assert_eq(PackPopup.focus_anchor(_control("PackPopup")).get("pinned_id"), item_id)
			if _control(node_name) == null:
				await _click_step("MoreActions")
			await _click_step(node_name, disabled)
			return
	var plan := PackPopupPlan.click_plan(_main, node_name)
	for index: int in plan.size():
		await _click_step(plan[index], disabled and index == plan.size() - 1)


func _click_step(node_name: String, disabled: bool = false) -> void:
	var button := await _button(node_name)
	if button == null:
		return
	assert_eq(button.disabled, disabled, node_name)
	var point := button.get_global_rect().get_center()
	var move := InputEventMouseMotion.new()
	move.position = point
	move.global_position = point
	_view.push_input(move, true)
	await _settle()
	for down: bool in [true, false]:
		var press := InputEventMouseButton.new()
		press.position = point
		press.global_position = point
		press.button_index = MOUSE_BUTTON_LEFT
		press.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
		press.pressed = down
		_view.push_input(press, true)
		await _settle()


func _key(code: Key) -> void:
	for down: bool in [true, false]:
		var key := InputEventKey.new()
		key.keycode = code
		key.physical_keycode = code
		key.pressed = down
		_view.push_input(key, true)
		await _settle()


func _text(node_name: String, root: Node = null) -> String:
	var control := _control(node_name, root)
	assert_not_null(control, node_name)
	return _label_text(control) if control != null else ""


func _label_text(node: Node) -> String:
	if node is Label:
		return node.text
	var texts := PackedStringArray()
	for child: Node in node.get_children():
		var child_text := _label_text(child)
		if not child_text.is_empty():
			texts.append(child_text)
	return "\n".join(texts)


func _hashes() -> Array[String]:
	var out: Array[String] = []
	for file: String in [ProfileSaveStore.FILE_NAME, ProfileSaveStore.BACKUP_NAME]:
		var path := W2 + file
		out.append(FileAccess.get_sha256(path) if FileAccess.file_exists(path) else "")
	return out


func _stage(pack: int, stash: int) -> bool:
	await _click("MenuInventory")
	await _click("Equip_item_1")
	assert_eq(_runtime.menu_projection().equipment.weapon.item_instance_id, "item_1")
	var save := _runtime.snapshot()
	var diag := ValidationResult.new()
	var kit := V101W2PlaytestPolicy.create_reward_kit(diag)
	var items := V101ItemWireCodec.decode(save, kit.catalog(diag), diag)
	if items == null:
		fail_test(diag.summary())
		return false
	var character := &"char_1"
	var definition := V101W2TrialWeaponDefinitions.schema2_template_id(&"sword")
	var stats: Array[ItemRolledValue] = [
		ItemRolledValue.create(&"", StatRegistry.PHYSICAL_ATK, StatRegistry.FLAT, 21)]
	for i: int in range(stash + pack - items.inventory(character).size()):
		items = items.stage_admit(character, definition, &"bronze", stats, [], diag)
		if items == null:
			fail_test(diag.summary())
			return false
		if i < stash:
			items = items.stage_transfer(character, items.inventory(character).back(), true, true, diag)
			if items == null:
				fail_test(diag.summary())
				return false
	assert_eq(items.inventory(character).size(), pack)
	assert_eq(items.shared_stash().size(), stash)
	save.merge(V101ItemWireCodec.encode_item_fields(items, diag), true)
	save.characters.char_1.merge(V101ItemWireCodec.encode_location(items, character), true)
	assert_true(diag.is_valid(), diag.summary())
	var write := _game.profile_store.save_snapshot(SaveSnapshot.create(save))
	assert_true(write.succeeded(), write.diagnostics.summary())
	return write.succeeded() and await _reopen()


func _row(node_name: String, number: String, family: String, placeholder: String,
		template_id: StringName) -> void:
	var row := _control(node_name)
	assert_not_null(row, node_name)
	if row == null:
		return
	# A grid cell has no room for a name; the tooltip carries the family while metadata keeps the exact copy.
	assert_string_contains(_label_text(row) + (row as Button).tooltip_text if row is Button else _label_text(row), family)
	assert_eq(row.get_meta("item_id"), "item_" + number)
	assert_null(row.find_child("ItemCopyNumber", true, false))
	var icon := _control("ItemIcon", row)
	assert_not_null(icon)
	if icon == null:
		return
	assert_gte(icon.size.x, 40.0, "The icon is large, not the old 30 px.")
	assert_almost_eq(icon.size.x, icon.size.y, 0.01, "The icon is square.")
	assert_eq(icon.call("placeholder_text"), placeholder)
	var texture: Texture2D = icon.call("registered_icon_texture")
	var entry: GearDisplay.Entry = icon.get("entry")
	assert_not_null(entry)
	if entry != null:
		assert_eq(entry.template_id, template_id, "Presentation must preserve the exact committed W2 identity.")
	assert_true(REFRESHED_ICON_PINS.has(template_id), "An explicit canonical W2 icon pin is required.")
	assert_not_null(texture, "The exact W2 artwork must load, with no other-family or procedural substitution.")
	if texture != null and REFRESHED_ICON_PINS.has(template_id):
		var expected: Array = REFRESHED_ICON_PINS[template_id]
		assert_eq(texture.resource_path, expected[0])
		assert_eq(FileAccess.get_sha256(texture.resource_path), expected[1])


func _capacity_case(size: Vector2i) -> void:
	if not await _boot(size) or not await _stage(44, 24):
		return
	var chest := _control("MenuInventory") as Button
	assert_not_null(chest)
	if chest != null:
		assert_not_null(chest.icon)
		assert_eq(chest.get_theme_constant("icon_max_width"), 30)
	await _click("MenuInventory")
	assert_eq(_text("CapacityChip"), "44 / 50")
	assert_string_contains(_text("SharedStashFullHint"), "Shared Stash is full.")
	var stash_hint := _control("SharedStashFullHint")
	var popup := _control("PackAndEquipment")
	assert_not_null(popup)
	assert_null(_control("MenuPackScroll"), "The typed Pack is a modal, not a scrolled menu column.")
	if stash_hint != null and popup != null:
		assert_true(_main.get_viewport_rect().encloses(popup.get_global_rect()), "The whole popup fits the 1920x1080 canvas.")
		assert_true(_main.get_viewport_rect().has_point(stash_hint.get_global_rect().get_center()),
			"Full Stash notice is visible on open, before scrolling.")
	assert_eq(_control("PackGrid").get_meta("slots"), 50, "Pack is exactly 50 cells.")
	assert_eq(_control("PackGrid").get_child_count(), 50, "Every Pack cell can receive a drop.")
	var saved := _hashes()
	var prior := _runtime.snapshot()
	var full := _game.transfer_stash(&"item_3", true, _runtime.revision())
	assert_eq(full.get("reason"), V101ProfileItems.CODE_FULL)
	await _click("Deposit_item_3", true)
	assert_eq(_runtime.snapshot(), prior, "Stash rejects copy 25 with Pack space remaining.")
	assert_eq(_hashes(), saved)

	_row("Slot_weapon", "1", "Sword", "", &"w2_trial_v2_sword")
	_row("Item_item_2", "2", "Slingshot", "", &"w2_trial_v2_slingshot")
	_row("Item_item_3", "3", "Wand", "", &"w2_trial_v2_wand")
	_row("Item_item_4", "4", "Gloves", "", &"w2_trial_v2_gloves")
	_row("Item_item_5", "5", "Dagger", "", &"w2_trial_v2_dagger")

	assert_eq(PackPopup.focus_anchor(_control("PackPopup")).get("pinned_id"), "item_3")
	await _key(KEY_ESCAPE)
	assert_not_null(_control("PackAndEquipment"), "Escape dismisses the card before the Bag.")
	assert_eq(PackPopup.focus_anchor(_control("PackPopup")).get("pinned_id"), "")
	var sorted_index := -1
	var view := await _button("Item_item_3")
	if view != null:
		view.grab_focus()
		assert_eq(_view.gui_get_focus_owner(), view)
		await _key(KEY_ENTER)
		assert_eq(PackPopup.focus_anchor(_control("PackPopup")).get("pinned_id"), "item_3")
		var before_sort := view.get_index()
		await _click_step("PackSort")
		sorted_index = view.get_index()
		assert_ne(sorted_index, before_sort, "The physical sort click actually moved the pinned wand.")
		assert_eq(PackPopup.focus_anchor(_control("PackPopup")).get("pinned_id"), "item_3")
		await _click("PackShowRolls")
		assert_string_contains(_text("SelectedItemRolls"), "Wand")
		assert_string_contains(_text("SelectedItemRolls"), "Magic Atk: +20")
		assert_string_contains(_text("EquippedItemRolls"), "Sword")
		assert_string_contains(_text("EquippedItemRolls"), "Physical Atk: +20")
	assert_eq(_runtime.snapshot(), prior, "Keyboard inspection does not mutate in-memory ownership.")
	assert_eq(_hashes(), saved, "Keyboard inspection does not write either save.")

	await _key(KEY_ESCAPE)
	await _click_step("PackClose")
	await _click("MenuInventory")
	assert_eq(_control("Item_item_3").get_index(), sorted_index,
		"Native Pack sort persists after closing and reopening the modal.")
	await _click("StashTab")
	var stash_grid := _control("StashGrid")
	assert_not_null(stash_grid)
	if stash_grid != null:
		assert_eq(stash_grid.get_meta("slots"), 24, "Shared Stash is exactly 24 cells.")
		assert_eq(stash_grid.get_child_count(), 24)
	var stash_ids := _runtime.stash_ids()
	var copies: Dictionary = prior.item_instances
	if not stash_ids.is_empty():
		var first := String(stash_ids[0])
		_row("StashItem_" + first, first.trim_prefix("item_"), "Sword", "", &"w2_trial_v2_sword")
	for index: int in 6:
		var id := stash_ids[index]
		await _click("Withdraw_" + String(id))
		var remounted := _control("PackPopup").find_child("Item_item_3", true, false)
		assert_eq(remounted.get_index(), sorted_index,
			"Rebuilding the modal after a transfer does not reset the sorted layout.")
		assert_eq(_runtime.inventory_ids().size(), 45 + index)
		assert_eq(_runtime.stash_ids().size(), 23 - index)
		assert_has(_runtime.inventory_ids(), id)
		assert_eq(_runtime.snapshot().item_instances[String(id)], copies[String(id)])
		assert_eq(_text("CapacityChip"), "%d / 50" % (45 + index))

	var next := stash_ids[6]
	var filled := _runtime.snapshot()
	var current := _hashes()
	await _click("BagTab")
	assert_string_contains(_text("TypedPackCapacityHint"), "Pack full.")
	full = _game.transfer_stash(next, false, _runtime.revision())
	assert_eq(full.get("reason"), V101ProfileItems.CODE_FULL)
	await _click("Withdraw_" + String(next), true)
	assert_eq(_runtime.snapshot(), filled, "Pack rejects copy 51; original stays in Stash.")
	assert_eq(_hashes(), current)
	assert_true(await _reopen())
	assert_eq(_runtime.snapshot(), filled, "Cold reload preserves exact IDs, stats, and locations.")
	await _click("MenuInventory")
	assert_eq(_text("CapacityChip"), "50 / 50")
	await _click("StashTab")
	assert_string_contains(_text("SharedStashHeading"), "18 / 24")


func test_real_pack_equip_keeps_the_canonical_dagger_name_and_r03_icon() -> void:
	if not await _boot(Vector2i(1920, 1080)):
		return
	await _click("MenuInventory")
	_row("Item_item_5", "5", "Dagger", "", &"w2_trial_v2_dagger")
	await _click("Equip_item_5")
	var model := _game.get_read_model()
	var equipped: Dictionary = model.get("equipment", {}).get("weapon", {})
	assert_eq(equipped.get("item_instance_id"), "item_5")
	assert_eq(equipped.get("template_id"), "w2_trial_v2_dagger")
	assert_eq(model.get("weapon_family"), "dagger")
	_row("Slot_weapon", "5", "Dagger", "", &"w2_trial_v2_dagger")


func test_inventory_720p_real_menu_paths() -> void:
	await _capacity_case(Vector2i(1280, 720))


func test_inventory_1080p_real_menu_paths() -> void:
	await _capacity_case(Vector2i(1920, 1080))


func _loot_case(full: bool) -> void:
	if not await _boot(Vector2i(1920, 1080)) or not await _stage(50 if full else 4, 0):
		return
	var before := _runtime.snapshot()
	assert_eq(_runtime.selected_row().first_loot_state, V101ProfileSaveCodec.FIRST_LOOT_ELIGIBLE)
	await _click("StartRun")
	_game.clock().set_process(false)
	_game.clock().process_window_frame(0.0, false)
	assert_eq(_game.app_state, MvpGame.AppState.RUNNING)
	for i: int in 900:
		if _runtime.selected_row().first_loot_state != V101ProfileSaveCodec.FIRST_LOOT_ELIGIBLE:
			break
		if _game.step() == null:
			break
	assert_ne(_runtime.selected_row().first_loot_state, V101ProfileSaveCodec.FIRST_LOOT_ELIGIBLE,
		"Ordinary combat must earn a real first-eligible reward, not an injected callback.")
	var earned := _runtime.snapshot()
	var status := _main.get("_status") as Label
	assert_not_null(status, "Real HUD toast shows the loot disposition.")
	if status == null:
		return
	var toast_strip := _main.get("_toast_strip") as Control
	assert_not_null(toast_strip, "The reward toast is the fixed chip strip.")
	if toast_strip != null:
		assert_true(toast_strip.is_visible_in_tree())
		assert_eq(toast_strip.call("mode"), &"chips", "Reward feedback shows as icon chips.")
	var feedback := status.text
	if full:
		assert_string_contains(feedback, "INVENTORY FULL")
		assert_string_contains(feedback, " ON THE FLOOR")  # Owner decision 2026-12-23.
		assert_eq(_game.get_read_model()["floor_loot"].size(), 1)
		assert_eq(earned.item_instances, before.item_instances)
		assert_eq(earned.next_item_counter, before.next_item_counter)
		assert_eq(_runtime.inventory_ids().size(), 50)
	else:
		assert_string_contains(feedback, "FOUND")
		assert_eq(earned.next_item_counter, before.next_item_counter + 1)
	await _click("ReturnToMenu")
	assert_eq(_game.app_state, MvpGame.AppState.MENU)
	await _click("MenuInventory")
	var markers := _main.find_children("NewLoot_*", "Control", true, false)
	if full:
		assert_true(markers.is_empty(), "Rejected offer must not mark any item NEW.")
		assert_string_contains(_text("TypedPackCapacityHint"), "Pack full.")
	else:
		var expected := "NewLoot_item_%d" % before.next_item_counter
		assert_eq(markers.size(), 1)
		assert_eq(_text(expected), "NEW")
		var row := _control("Item_item_%d" % before.next_item_counter)
		assert_not_null(row)
		if row != null:
			assert_eq(row.get_meta("item_id"), "item_%d" % before.next_item_counter)


func test_real_admitted_loot_marks_only_its_copy_new() -> void:
	await _loot_case(false)


func test_real_rejected_loot_is_reported_on_the_floor_and_not_new() -> void:
	await _loot_case(true)
