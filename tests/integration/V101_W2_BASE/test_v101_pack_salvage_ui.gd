extends GutTest
## Drive the actual rendered layout's InputEvents, not Button.pressed callbacks.
const MAIN := preload("res://game/presentation/mvp/mvp_main.tscn")
const Fixture = preload("res://tests/support/v101_mvp_scene_fixture.gd")
const DIR := "user://saves_v101/w2_salvage_ui_test/"
const STOCK := "user://saves/w2_salvage_ui_test/"


## The pilot Pack holds only Bronze, which now salvages in one click (covered in
## V101_LOOP_FLOOR_LOOT_UI). This drives the confirmation that Silver and Gold still use.
class ConfirmingMain extends "res://tests/support/v101_mvp_scene_fixture.gd":
	func _needs_salvage_confirmation(_quote: Dictionary) -> bool:
		return true


var _main: Control
var _viewport: SubViewport
var _store: ProfileSaveStore
var _runtime: V101ProfileRuntime
var _game: MvpGame
var _quit_policy: bool
var _catalog: Dictionary


func before_each() -> void:
	_quit_policy = get_tree().auto_accept_quit
	_catalog = V101W1BattleContent.item_catalog()
	for dir: String in [DIR, STOCK]:
		DirAccess.make_dir_recursive_absolute(dir)
		for name: String in DirAccess.get_files_at(dir):
			DirAccess.remove_absolute(dir + name)


func after_each() -> void:
	if is_instance_valid(_viewport):
		_viewport.free()
	get_tree().auto_accept_quit = _quit_policy
	for dir: String in [DIR, STOCK]:
		for name: String in DirAccess.get_files_at(dir):
			DirAccess.remove_absolute(dir + name)
		DirAccess.remove_absolute(dir)


func _open(size: Vector2i, stock: bool = false) -> void:
	_viewport = SubViewport.new()
	_viewport.size = size
	_viewport.size_2d_override = Vector2i(1920, 1080)
	_viewport.size_2d_override_stretch = true
	add_child(_viewport)
	_main = MAIN.instantiate() as Control
	var diag := ValidationResult.new()
	if stock:
		_store = ProfileSaveStore.create(STOCK)
	else:
		_store = ProfileSaveStore.create_v101(_catalog, diag, DIR)
		var pilot := V101ConquestRewards.create_representative_pilot(_catalog, diag)
		_runtime = V101ProfileRuntime.create(_store, _catalog, diag, pilot)
		assert_not_null(_runtime, diag.summary())
	_main.set_script(ConfirmingMain)
	assert_true(bool(_main.call("inject_fixture", _store if stock else null, _runtime if not stock else null)))
	_viewport.add_child(_main)
	_game = _main.get("_game")
	_game.clock().set_process(false)
	await _settle()
	assert_eq(_viewport.size, size)
	assert_eq(_main.get_viewport_rect().size, Vector2(1920, 1080))


func _settle() -> void:
	await get_tree().process_frame
	await get_tree().process_frame


func _control(name: String) -> Control:
	for node: Node in _main.find_children(name, "Control", true, false):
		if not node.is_queued_for_deletion():
			return node as Control
	return null


func _click(name: String) -> void:
	var button := _control(name) as Button
	assert_not_null(button, name)
	if button == null:
		return
	assert_true(button.is_visible_in_tree() and not button.disabled, name)
	var ancestor: Node = button.get_parent()
	while is_instance_valid(ancestor) and ancestor != _main:
		if ancestor is ScrollContainer:
			(ancestor as ScrollContainer).ensure_control_visible(button)
			await _settle()
		ancestor = ancestor.get_parent()
	var point := button.get_global_rect().get_center()
	assert_true(_main.get_viewport_rect().has_point(point), name + " inside canvas")
	await _tap(point)


func _tap(point: Vector2, repeated: bool = false) -> void:
	var move := InputEventMouseMotion.new()
	move.position = point
	move.global_position = point
	_viewport.push_input(move, true)
	await get_tree().process_frame
	for down: bool in [true, false]:
		var mouse := InputEventMouseButton.new()
		mouse.position = point
		mouse.global_position = point
		mouse.button_index = MOUSE_BUTTON_LEFT
		mouse.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
		mouse.pressed = down
		mouse.double_click = repeated and down
		_viewport.push_input(mouse, true)
		await get_tree().process_frame
	await _settle()


func _key(keycode: Key) -> void:
	for down: bool in [true, false]:
		var key := InputEventKey.new()
		key.keycode = keycode
		key.physical_keycode = keycode
		key.pressed = down
		_viewport.push_input(key, true)
		await get_tree().process_frame
	await _settle()


func _token() -> int:
	return int((_main.get("_salvage_prompt") as Dictionary).get("action_id", -1))


func _hashes() -> Array[String]:
	return [FileAccess.get_sha256(DIR + ProfileSaveStore.FILE_NAME),
		FileAccess.get_sha256(DIR + ProfileSaveStore.BACKUP_NAME)]


func _select_wand() -> void:
	await _click("MenuInventory")
	await _click("Item_item_2")
	var button := _control("OpenPackSalvage")
	assert_not_null(button)
	if button != null:
		assert_true(button.is_visible_in_tree())
		assert_true(_control("ItemDetail").is_ancestor_of(button), "Action lives once inside the detail card.")
	assert_null(_control("PackSalvageConfirmation"))


func _check_confirmation_geometry() -> void:
	var prompt := _control("PackSalvageConfirmation")
	var cancel := _control("CancelPackSalvage")
	var confirm := _control("ConfirmPackSalvage")
	assert_not_null(prompt)
	assert_not_null(cancel)
	assert_not_null(confirm)
	if prompt == null or cancel == null or confirm == null:
		return
	var quote := _control("PackSalvageQuote") as Label
	assert_not_null(quote)
	if quote != null:
		assert_string_contains(quote.text, "Starter Wand #2 (Bronze)")
		assert_string_contains(quote.text, "+1 Gold and +1 Cogs")
		assert_string_contains(quote.text, "Permanently")
	for control: Control in [prompt, confirm, cancel]:
		assert_true(_main.get_viewport_rect().encloses(control.get_global_rect()), String(control.name) + " inside viewport.")
	assert_false(cancel.get_global_rect().intersects(confirm.get_global_rect()))
	assert_true(cancel.size.y >= 36.0 and confirm.size.y >= 36.0)
	assert_eq(_viewport.gui_get_focus_owner(), cancel, "The destructive confirmation must never get default focus.")


func test_pointer_quote_cancels_without_writes_and_keyboard_defaults_cancel_at_720() -> void:
	await _open(Vector2i(1280, 720))
	var before := _runtime.snapshot()
	var bytes := _hashes()
	await _select_wand()
	await _click("OpenPackSalvage")
	_check_confirmation_geometry()
	var old := _token()
	assert_gt(old, 0)
	assert_eq(_runtime.snapshot(), before)
	assert_eq(_hashes(), bytes)
	await _click("CancelPackSalvage")
	assert_null(_control("PackSalvageConfirmation"))
	assert_false(_game.confirm_pack_salvage(old).accepted)
	await _click("OpenPackSalvage")
	_check_confirmation_geometry()
	await _key(KEY_ENTER)
	assert_null(_control("PackSalvageConfirmation"), "Enter on the default focus must cancel, not credit.")
	await _click("OpenPackSalvage")
	await _key(KEY_ESCAPE)
	assert_null(_control("PackSalvageConfirmation"))
	assert_not_null(_control("Item_item_2"), "Escape dismisses only the confirmation before closing the Pack.")
	assert_eq(_runtime.snapshot(), before)
	assert_eq(_hashes(), bytes)


func test_pointer_confirmation_commits_exact_item_once_at_1080() -> void:
	await _open(Vector2i(1920, 1080))
	var before := _runtime.snapshot()
	await _select_wand()
	await _click("OpenPackSalvage")
	_check_confirmation_geometry()
	var token := _token()
	await _click("ConfirmPackSalvage")
	assert_null(_control("Item_item_2"))
	assert_not_null(_control("Item_item_1"))
	assert_null(_control("PackSalvageConfirmation"))
	before["characters"]["char_1"]["inventory"].erase("item_2")
	before["characters"]["char_1"]["wallet"] = {"gold": "1", "cogs": "1"}
	before["item_instances"].erase("item_2")
	assert_eq(_runtime.snapshot(), before)
	var bytes := _hashes()
	assert_false(_game.confirm_pack_salvage(token).accepted)
	assert_eq(_hashes(), bytes)
	var cold := ProfileSaveStore.create_v101(_catalog, ValidationResult.new(), DIR).load_snapshot()
	assert_true(cold.has_profile())
	if cold.has_profile():
		assert_eq(cold.snapshot.duplicate_data(), before)


func test_pack_close_view_change_and_revision_change_invalidate_distinct_tokens() -> void:
	await _open(Vector2i(1280, 720))
	await _select_wand()
	await _click("OpenPackSalvage")
	var closed := _token()
	var unchanged := _hashes()
	await _click("PackClose")
	assert_null(_control("PackSalvageConfirmation"))
	assert_false(_game.confirm_pack_salvage(closed).accepted)
	assert_eq(_hashes(), unchanged)
	await _select_wand()
	await _click("OpenPackSalvage")
	var changed_view := _token()
	await _click("Item_item_1")
	assert_null(_control("PackSalvageConfirmation"))
	assert_false(_game.confirm_pack_salvage(changed_view).accepted)
	assert_eq(_hashes(), unchanged)
	await _click("Item_item_2")
	await _click("OpenPackSalvage")
	var stale := _token()
	assert_true(_game.transfer_stash(&"item_1", true, _runtime.revision()).accepted)
	await _settle()
	assert_null(_control("PackSalvageConfirmation"))
	var moved := _hashes()
	assert_false(_game.confirm_pack_salvage(stale).accepted)
	assert_eq(_hashes(), moved)
	assert_has(_runtime.inventory_ids(), &"item_2")
	assert_eq(_runtime.selected_row()["wallet"], {"gold": "0", "cogs": "0"})


func test_pointer_storage_failure_keeps_item_then_requires_fresh_confirmation() -> void:
	await _open(Vector2i(1920, 1080))
	var before := _runtime.snapshot()
	var bytes := _hashes()
	await _select_wand()
	await _click("OpenPackSalvage")
	var spent := _token()
	_store.fault_hook = func(phase: String) -> bool: return phase == "after_temp_verify"
	await _click("ConfirmPackSalvage")
	_store.fault_hook = Callable()
	var feedback := _control("PackLoadoutFeedback") as Label
	assert_not_null(feedback)
	if feedback != null:
		assert_string_contains(feedback.text, "Item kept")
	assert_not_null(_control("Item_item_2"))
	assert_null(_control("PackSalvageConfirmation"))
	assert_eq(_runtime.snapshot(), before)
	assert_eq(_hashes(), bytes)
	assert_false(_game.confirm_pack_salvage(spent).accepted)
	await _click("OpenPackSalvage")
	assert_ne(_token(), spent)
	await _click("ConfirmPackSalvage")
	assert_false(_runtime.inventory_ids().has(&"item_2"))
	assert_eq(_runtime.selected_row()["wallet"], {"gold": "1", "cogs": "1"})


func test_equip_stash_and_live_detail_never_offer_salvage() -> void:
	await _open(Vector2i(1280, 720))
	assert_true(_game.equip("item_1", _runtime.revision()).accepted)
	assert_true(_game.transfer_stash(&"item_2", true, _runtime.revision()).accepted)
	await _settle()
	await _click("MenuInventory")
	await _click("Inspect_item_1")
	assert_false(_control("OpenPackSalvage").is_visible_in_tree())
	await _click("StashItem_item_2")
	assert_false(_control("OpenPackSalvage").is_visible_in_tree())
	assert_false(_game.request_pack_salvage(&"item_2", &"char_1", _runtime.revision()).accepted)
	assert_true(_game.transfer_stash(&"item_2", false, _runtime.revision()).accepted)
	await _settle()
	await _click("OpenPackSalvage")
	var token := _token()
	assert_true(_game.start_run(_runtime.revision()).accepted)
	_game.clock().set_process(false)
	await _settle()
	assert_eq(_game.app_state, MvpGame.AppState.RUNNING)
	assert_false(_game.confirm_pack_salvage(token).accepted)
	await _click("CombatInventory")
	await _click("Item_item_2")
	# Salvage works in a run too, once the runtime offers it; the old menu token stays dead.
	var offered := _control("OpenPackSalvage")
	assert_eq(offered != null and offered.is_visible_in_tree(), _game.has_method(&"salvage_pack_now"))
	assert_null(_control("PackSalvageConfirmation"))
	assert_has(_runtime.inventory_ids(), &"item_2")
	assert_eq(_runtime.selected_row()["wallet"], {"gold": "0", "cogs": "0"})


func test_stock_pack_does_not_gain_a_salvage_action() -> void:
	await _open(Vector2i(1280, 720), true)
	await _click("MenuInventory")
	assert_null(_control("OpenPackSalvage"))
	assert_null(_control("PackSalvageConfirmation"))
	assert_false(_game.request_pack_salvage(&"item_1", &"char_1", 1).accepted)



func _verify_fresh_pointer_salvage(size: Vector2i) -> void:
	await _open(size)
	await _select_wand()
	var opener := _control("OpenPackSalvage")
	assert_not_null(opener)
	if opener == null:
		return
	var old_rect := opener.get_global_rect()
	# The upper strip of the opener overlapped the old confirm geometry.
	var opening_point := Vector2(old_rect.get_center().x, old_rect.position.y + 6.0)
	var before := _runtime.snapshot()
	var bytes := _hashes()
	await _tap(opening_point)
	var token := _token()
	assert_gt(token, 0)
	var confirm := _control("ConfirmPackSalvage")
	assert_not_null(confirm)
	if confirm == null:
		return
	var commit_rect := confirm.get_global_rect()
	assert_false(old_rect.intersects(commit_rect), "Entire opener and irreversible action hit areas must be disjoint.")
	_check_confirmation_geometry()
	for flagged: bool in [false, true]:
		await _tap(opening_point, flagged)
		assert_eq(_token(), token, "Repeat taps at opener must neither confirm nor cancel.")
		assert_eq(_runtime.snapshot(), before)
		assert_eq(_hashes(), bytes)
	await _tap(commit_rect.get_center(), true)
	assert_eq(_token(), token, "A marked double-click is never a fresh confirmation, even over Confirm.")
	assert_eq(_runtime.snapshot(), before)
	assert_eq(_hashes(), bytes)
	await _tap(commit_rect.get_center())
	assert_null(_control("Item_item_2"), "Only the relocated fresh gesture commits.")
	assert_eq(_runtime.selected_row()["wallet"], {"gold": "1", "cogs": "1"})
	assert_false(_game.confirm_pack_salvage(token).accepted)


func test_repeated_pointer_cannot_click_through_salvage_at_720() -> void:
	await _verify_fresh_pointer_salvage(Vector2i(1280, 720))


func test_repeated_pointer_cannot_click_through_salvage_at_1080() -> void:
	await _verify_fresh_pointer_salvage(Vector2i(1920, 1080))


func test_enter_retains_a_live_focus_through_pack_equip_start_and_return() -> void:
	await _open(Vector2i(1280, 720))
	assert_eq(_viewport.gui_get_focus_owner(), _control("MenuInventory"), "Start is initially disabled.")
	await _key(KEY_ENTER)
	assert_not_null(_control("PackPopup"))
	assert_eq(_viewport.gui_get_focus_owner(), _control("Item_item_1"), "Opening the modal focuses its first item.")
	assert_not_null(_control("Equip_item_1"), "The focused cell is selected and offers its action.")
	_control("Equip_item_1").grab_focus()
	await _key(KEY_ENTER)
	assert_true(_runtime.can_start_conquest())
	var live := _viewport.gui_get_focus_owner()
	assert_true(live != null and live.is_visible_in_tree() and _control("PackPopup").is_ancestor_of(live),
		"Enter on Equip keeps a live focus inside the open modal.")
	await _key(KEY_ESCAPE)
	assert_null(_control("PackPopup"))
	assert_null(_control("Equip_item_1"))
	assert_eq(_viewport.gui_get_focus_owner(), _control("MenuInventory"), "Escape returns focus to the opener.")
	_control("StartRun").grab_focus()
	await _key(KEY_ENTER)
	assert_eq(_game.app_state, MvpGame.AppState.RUNNING)
	assert_eq(_viewport.gui_get_focus_owner(), _control("Speed_1"))
	_control("Speed_4").grab_focus()
	await _key(KEY_ENTER)
	assert_eq(_game.time_scale, 4)
	assert_eq(_viewport.gui_get_focus_owner(), _control("Speed_4"))
	_control("ReturnToMenu").grab_focus()
	await _key(KEY_ENTER)
	assert_eq(_game.app_state, MvpGame.AppState.MENU)
	assert_eq(_viewport.gui_get_focus_owner(), _control("StartRun"))


func test_the_final_weapon_shows_a_disabled_salvage_action() -> void:
	await _open(Vector2i(1280, 720))
	await _select_wand()
	await _click("OpenPackSalvage")
	await _click("ConfirmPackSalvage")
	await _click("Item_item_1")
	var button := _control("OpenPackSalvage") as Button
	assert_not_null(button)
	if button != null:
		assert_true(button.is_visible_in_tree() and button.disabled)
		assert_eq(button.text, "KEEP LAST WEAPON")
	assert_false(_game.request_pack_salvage(&"item_1", &"char_1", _runtime.revision()).accepted)
	assert_eq(_runtime.inventory_ids(), [&"item_1"])
