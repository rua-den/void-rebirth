extends GutTest
## Drive the actual rendered layout's InputEvents, not Button.pressed callbacks.
## Bronze goes on one click (owner decision 2026-12-23), so the confirmation is driven with a
## Silver fixture ring (#3).
const MAIN := preload("res://game/presentation/mvp/mvp_main.tscn")
const Fixture = preload("res://tests/support/v101_mvp_scene_fixture.gd")
const PackPopup = preload("res://game/presentation/screens/inventory/pack_popup.gd")
const DIR := "user://saves_v101/w2_salvage_ui_test/"
const STOCK := "user://saves/w2_salvage_ui_test/"
var _main: Control
var _viewport: SubViewport
var _store: ProfileSaveStore
var _runtime: V101ProfileRuntime
var _game: MvpGame
var _quit_policy: bool
var _catalog: Dictionary


func before_each() -> void:
	# Each case starts a new profile with recycled item IDs. Isolate its saved grid too.
	if not Fixture._isolated_root().is_empty():
		DirAccess.remove_absolute("user://pack_slot_layout.cfg")
	_quit_policy = get_tree().auto_accept_quit
	_catalog = V101W1BattleContent.item_catalog()
	var ring := V101ItemTemplate.new()
	ring.template_id = &"salvage_fixture_ring"
	ring.slot_id = &"ring"
	ring.class_eligibility = [&"base"]
	ring.allowed_quality_ids = [&"silver"]
	ring.affix_pool_id = &"salvage_fixture_pool"
	ring.main_roll_rules = [ItemRollRule.create(&"silver", &"", &"max_hp", &"flat", 8, 8)]
	ring.affix_rules = [ItemRollRule.create(&"silver", &"fixture_def", &"physical_def", &"flat", 2, 2),
		ItemRollRule.create(&"silver", &"fixture_hp", &"max_hp", &"flat", 1, 1)]
	_catalog[ring.template_id] = ring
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


func _open(size: Vector2i, stock: bool = false, full_wallet: bool = false) -> void:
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
		_add_silver_ring(diag, full_wallet)
		_runtime = V101ProfileRuntime.create(_store, _catalog, diag, pilot)
	_main.set_script(Fixture)
	assert_true(bool(_main.call("inject_fixture", _store if stock else null, _runtime if not stock else null)))
	_viewport.add_child(_main)
	_game = _main.get("_game")
	_game.clock().set_process(false)
	await _settle()
	assert_eq(_viewport.size, size)
	assert_eq(_main.get_viewport_rect().size, Vector2(1920, 1080))


## Stores a new profile whose Pack also holds the Silver ring as item_3.
func _add_silver_ring(diag: ValidationResult, full_wallet: bool) -> void:
	assert_true(_runtime.initialize(12345).has_profile())
	var profile := _runtime.snapshot()
	if full_wallet:
		profile["characters"]["char_1"]["wallet"]["gold"] = str(SaveWireNumbers.MAX_SAFE_INTEGER)
	var items := V101ItemWireCodec.decode(profile, _catalog, diag)
	var main: Array[ItemRolledValue] = [ItemRolledValue.create(&"", &"max_hp", &"flat", 8)]
	var affixes: Array[ItemRolledValue] = [ItemRolledValue.create(&"fixture_def", &"physical_def", &"flat", 2),
		ItemRolledValue.create(&"fixture_hp", &"max_hp", &"flat", 1)]
	items = items.stage_admit(&"char_1", &"salvage_fixture_ring", &"silver", main, affixes, diag)
	assert_not_null(items, diag.summary())
	profile.merge(V101ItemWireCodec.encode_item_fields(items, diag), true)
	profile["characters"]["char_1"].merge(V101ItemWireCodec.encode_location(items, &"char_1"), true)
	var saved := _store.save_snapshot(SaveSnapshot.create(profile))
	assert_true(saved.succeeded(), saved.diagnostics.summary())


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
	var available := button.is_visible_in_tree() and not button.disabled
	assert_true(available, name + " must be visible and enabled")
	if not available:
		return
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


func _tab_to(name: String) -> bool:
	for index: int in 12:
		var focus := _viewport.gui_get_focus_owner()
		if focus != null and focus == _control(name):
			return true
		await _key(KEY_TAB)
	var focus := _viewport.gui_get_focus_owner()
	return focus != null and focus == _control(name)


func _token() -> int:
	var token := int((_main.get("_salvage_prompt") as Dictionary).get("action_id", -1))
	assert_gt(token, 0, "The pointer must open a live salvage quote.")
	return token


func _hashes() -> Array[String]:
	return [FileAccess.get_sha256(DIR + ProfileSaveStore.FILE_NAME),
		FileAccess.get_sha256(DIR + ProfileSaveStore.BACKUP_NAME)]


func _visible(name: String) -> bool:
	var control := _control(name)
	return control != null and control.is_visible_in_tree()


func _pin(cell: String) -> void:
	await _click(cell)
	assert_true(_visible("CloseItemCard"), cell + " must pin its item card")


func _select_silver() -> void:
	await _click("MenuInventory")
	await _pin("Item_item_3")
	var button := _control("OpenPackSalvage")
	assert_not_null(button)
	if button != null:
		assert_true(button.is_visible_in_tree())
		assert_not_null(button.find_parent("ItemCard"), "The pinned card owns the salvage action.")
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
		assert_eq(quote.get_meta("item_id"), "item_3")
		assert_string_contains(quote.text, "(Silver)")
		assert_false(quote.text.contains("#"))
		assert_string_contains(quote.text, "+2 Gold and +2 Cogs")
		assert_string_contains(quote.text, "Permanently")
	for control: Control in [prompt, confirm, cancel]:
		assert_true(_main.get_viewport_rect().encloses(control.get_global_rect()), String(control.name) + " inside viewport.")
	assert_false(cancel.get_global_rect().intersects(confirm.get_global_rect()))
	assert_true(cancel.size.y >= 36.0 and confirm.size.y >= 36.0)
	assert_eq(_viewport.gui_get_focus_owner(), cancel, "The destructive confirmation must never get default focus.")


func test_repeating_or_leaving_the_pinned_card_never_quotes_or_writes() -> void:
	await _open(Vector2i(1280, 720))
	var before := _runtime.snapshot()
	var bytes := _hashes()
	await _select_silver()
	await _click("Item_item_3")
	assert_false(_visible("CloseItemCard"), "Clicking the pinned item again dismisses the card.")
	await _pin("Item_item_3")
	await _tap(Vector2(2.0, 2.0))
	assert_false(_visible("CloseItemCard"), "Clicking outside dismisses the card.")
	assert_not_null(_control("PackPopup"))
	await _pin("Item_item_3")
	await _click("CloseItemCard")
	assert_false(_visible("CloseItemCard"), "The card's close button dismisses it.")
	assert_null(_control("PackSalvageConfirmation"))
	assert_eq(_runtime.snapshot(), before)
	assert_eq(_hashes(), bytes)


func test_pointer_quote_cancels_without_writes_and_keyboard_defaults_cancel_at_720() -> void:
	await _open(Vector2i(1280, 720))
	var before := _runtime.snapshot()
	var bytes := _hashes()
	await _select_silver()
	await _click("OpenPackSalvage")
	_check_confirmation_geometry()
	assert_eq(_control("PackAndEquipment").focus_behavior_recursive, Control.FOCUS_BEHAVIOR_DISABLED)
	await _key(KEY_TAB)
	assert_same(_viewport.gui_get_focus_owner(), _control("ConfirmPackSalvage"))
	await _key(KEY_TAB)
	assert_same(_viewport.gui_get_focus_owner(), _control("CancelPackSalvage"))
	var old := _token()
	await _click("Item_item_3")
	assert_true(_visible("PackSalvageConfirmation"), "A re-click on the pinned cell cannot strand an outstanding quote.")
	assert_true(_visible("CancelPackSalvage"))
	assert_eq(_token(), old)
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
	assert_not_null(_control("Item_item_3"), "Escape dismisses only the confirmation before closing the Pack.")
	assert_eq(_runtime.snapshot(), before)
	assert_eq(_hashes(), bytes)


func test_pointer_confirmation_commits_exact_item_once_at_1080() -> void:
	await _open(Vector2i(1920, 1080))
	var before := _runtime.snapshot()
	await _select_silver()
	await _click("OpenPackSalvage")
	_check_confirmation_geometry()
	var token := _token()
	await _click("ConfirmPackSalvage")
	assert_null(_control("Item_item_3"))
	assert_not_null(_control("Item_item_1"))
	assert_null(_control("PackSalvageConfirmation"))
	assert_same(_viewport.gui_get_focus_owner(), _control("Item_item_1"))
	await _key(KEY_ENTER)
	await _key(KEY_ENTER)
	assert_same(_viewport.gui_get_focus_owner(), _control("Item_item_1"))
	assert_not_null(_control("Item_item_2"), "Repeated Enter keeps the next item safe.")
	before["characters"]["char_1"]["inventory"].erase("item_3")
	before["characters"]["char_1"]["wallet"] = {"gold": "2", "cogs": "2"}
	before["item_instances"].erase("item_3")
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
	await _select_silver()
	await _click("OpenPackSalvage")
	var closed := _token()
	var unchanged := _hashes()
	await _click("PackClose")
	assert_null(_control("PackSalvageConfirmation"))
	assert_false(_game.confirm_pack_salvage(closed).accepted)
	assert_eq(_hashes(), unchanged)
	await _select_silver()
	await _click("OpenPackSalvage")
	var changed_view := _token()
	assert_ne(changed_view, closed)
	await _pin("Item_item_1")
	assert_null(_control("PackSalvageConfirmation"))
	assert_false(_game.confirm_pack_salvage(changed_view).accepted)
	assert_eq(_hashes(), unchanged)
	assert_eq(PackPopup.focus_anchor(_control("PackPopup"))["pinned_id"], "item_1")
	await _key(KEY_ESCAPE) # The pinned bronze card can cover the silver cell.
	assert_false(_visible("ItemCard"))
	assert_not_null(_control("PackPopup"), "Escape only dismisses the card.")
	await _pin("Item_item_3")
	assert_eq(PackPopup.focus_anchor(_control("PackPopup"))["pinned_id"], "item_3")
	await _click("OpenPackSalvage")
	_check_confirmation_geometry()
	var stale := _token()
	assert_ne(stale, changed_view)
	assert_true(_game.transfer_stash(&"item_1", true, _runtime.revision()).accepted)
	await _settle()
	assert_null(_control("PackSalvageConfirmation"))
	var moved := _hashes()
	assert_false(_game.confirm_pack_salvage(stale).accepted)
	assert_eq(_hashes(), moved)
	assert_has(_runtime.inventory_ids(), &"item_3")
	assert_eq(_runtime.selected_row()["wallet"], {"gold": "0", "cogs": "0"})


func test_pointer_storage_failure_keeps_item_then_requires_fresh_confirmation() -> void:
	await _open(Vector2i(1920, 1080))
	var before := _runtime.snapshot()
	var bytes := _hashes()
	await _select_silver()
	await _click("OpenPackSalvage")
	var spent := _token()
	_store.fault_hook = func(phase: String) -> bool: return phase == "after_temp_verify"
	await _click("ConfirmPackSalvage")
	_store.fault_hook = Callable()
	var feedback := _control("PackLoadoutFeedback") as Label
	assert_not_null(feedback)
	if feedback != null:
		assert_string_contains(feedback.text, "Item kept")
	assert_not_null(_control("Item_item_3"))
	assert_null(_control("PackSalvageConfirmation"))
	assert_eq(_runtime.snapshot(), before)
	assert_eq(_hashes(), bytes)
	assert_false(_game.confirm_pack_salvage(spent).accepted)
	await _click("OpenPackSalvage")
	assert_ne(_token(), spent)
	await _click("ConfirmPackSalvage")
	assert_false(_runtime.inventory_ids().has(&"item_3"))
	assert_eq(_runtime.selected_row()["wallet"], {"gold": "2", "cogs": "2"})


func test_pointer_confirmation_at_the_wallet_limit_keeps_item_and_disk_bytes() -> void:
	await _open(Vector2i(1920, 1080), false, true)
	var before := _runtime.snapshot()
	var bytes := _hashes()
	await _select_silver()
	await _click("OpenPackSalvage")
	var token := _token()
	await _click("ConfirmPackSalvage")
	var feedback := _control("PackLoadoutFeedback") as Label
	assert_not_null(feedback)
	if feedback != null:
		assert_true(feedback.is_visible_in_tree())
		assert_string_contains(feedback.text, "Wallet has no room")
	assert_null(_control("PackSalvageConfirmation"))
	assert_has(_runtime.inventory_ids(), &"item_3")
	assert_eq(_runtime.snapshot(), before)
	assert_false(_game.confirm_pack_salvage(token).accepted)
	assert_eq(_hashes(), bytes)


## Bronze has no confirmation, so a refused write must keep the item on that one click.
func _fail_one_click(refuse: Callable, restore: Callable) -> void:
	await _pin("Item_item_2")
	var before := _runtime.snapshot()
	var bytes := _hashes()
	refuse.call()
	await _click("OpenPackSalvage")
	restore.call()
	var feedback := _control("PackLoadoutFeedback") as Label
	assert_not_null(feedback)
	if feedback != null:
		assert_true(feedback.is_visible_in_tree())
		assert_string_contains(feedback.text, "Item kept")
	assert_not_null(_control("Item_item_2"))
	assert_null(_control("PackSalvageConfirmation"))
	assert_eq(_runtime.snapshot(), before)
	assert_eq(_hashes(), bytes)
	await _click("OpenPackSalvage")
	assert_false(_runtime.inventory_ids().has(&"item_2"), "The next click retries.")
	assert_eq(_runtime.selected_row()["wallet"], {"gold": "1", "cogs": "1"})


func test_a_failed_one_click_save_in_the_menu_keeps_the_item() -> void:
	await _open(Vector2i(1920, 1080))
	assert_true(_game.equip("item_1", _runtime.revision()).accepted)
	await _settle()
	await _click("MenuInventory")
	await _fail_one_click(
		func() -> void: _store.fault_hook = func(phase: String) -> bool: return phase == "after_temp_verify",
		func() -> void: _store.fault_hook = Callable())


func test_a_refused_one_click_salvage_in_a_run_keeps_the_item() -> void:
	await _open(Vector2i(1280, 720))
	assert_true(_game.equip("item_1", _runtime.revision()).accepted)
	assert_true(_game.start_run(_runtime.revision()).accepted)
	_game.clock().set_process(false)
	await _settle()
	await _click("CombatInventory")
	await _fail_one_click(
		func() -> void: _store.candidate_validator = func(_data: Dictionary) -> ValidationResult:
			var refused := ValidationResult.new()
			refused.add(ValidationResult.CODE_OUT_OF_RANGE, "test", "salvage", "Refused.")
			return refused,
		func() -> void: _store.candidate_validator = Callable())


func test_equipped_and_stashed_items_never_offer_salvage_and_a_run_keeps_the_offer() -> void:
	await _open(Vector2i(1280, 720))
	assert_true(_game.equip("item_1", _runtime.revision()).accepted)
	assert_true(_game.transfer_stash(&"item_2", true, _runtime.revision()).accepted)
	await _settle()
	await _click("MenuInventory")
	await _pin("Slot_weapon")
	assert_false(_visible("OpenPackSalvage"))
	await _click("StashTab")
	await _pin("StashItem_item_2")
	assert_false(_visible("OpenPackSalvage"))
	assert_false(_game.request_pack_salvage(&"item_2", &"char_1", _runtime.revision()).accepted)
	assert_true(_game.transfer_stash(&"item_2", false, _runtime.revision()).accepted)
	await _settle()
	await _click("BagTab")
	await _pin("Item_item_3")
	await _click("OpenPackSalvage")
	var token := _token()
	assert_true(_game.start_run(_runtime.revision()).accepted)
	_game.clock().set_process(false)
	await _settle()
	assert_eq(_game.app_state, MvpGame.AppState.RUNNING)
	assert_false(_game.confirm_pack_salvage(token).accepted)
	await _click("CombatInventory")
	await _pin("Item_item_2")
	assert_true(_visible("OpenPackSalvage"), "Salvage works during a run.")
	assert_null(_control("PackSalvageConfirmation"))
	assert_has(_runtime.inventory_ids(), &"item_2")
	assert_has(_runtime.inventory_ids(), &"item_3")
	assert_eq(_runtime.selected_row()["wallet"], {"gold": "0", "cogs": "0"})


func test_stock_pack_does_not_gain_a_salvage_action() -> void:
	await _open(Vector2i(1280, 720), true)
	await _click("MenuInventory")
	assert_null(_control("OpenPackSalvage"))
	assert_null(_control("PackSalvageConfirmation"))
	assert_false(_game.request_pack_salvage(&"item_1", &"char_1", 1).accepted)



func _verify_fresh_pointer_salvage(size: Vector2i) -> void:
	await _open(size)
	await _select_silver()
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
	assert_null(_control("Item_item_3"), "Only the relocated fresh gesture commits.")
	assert_eq(_runtime.selected_row()["wallet"], {"gold": "2", "cogs": "2"})
	assert_false(_game.confirm_pack_salvage(token).accepted)


func test_repeated_pointer_cannot_click_through_salvage_at_720() -> void:
	await _verify_fresh_pointer_salvage(Vector2i(1280, 720))


func test_repeated_pointer_cannot_click_through_salvage_at_1080() -> void:
	await _verify_fresh_pointer_salvage(Vector2i(1920, 1080))


func test_enter_retains_a_live_focus_through_pack_equip_start_and_return() -> void:
	await _open(Vector2i(1280, 720))
	assert_eq(_viewport.gui_get_focus_owner(), _control("MenuInventory"), "Start is initially disabled.")
	await _key(KEY_ENTER)
	var popup := _control("PackPopup")
	assert_not_null(popup)
	var opening_focus := _viewport.gui_get_focus_owner()
	assert_true(popup != null and opening_focus != null and popup.is_ancestor_of(opening_focus),
		"Opening Pack moves focus inside the modal.")
	var reached_item := await _tab_to("Item_item_1")
	assert_true(reached_item, "Tab reaches the first item.")
	if not reached_item:
		return
	await _key(KEY_ENTER)
	assert_true(_visible("CloseItemCard"), "Enter on the focused item pins its card.")
	assert_true(_visible("Equip_item_1"), "The pinned card offers Equip.")
	if not _visible("Equip_item_1"):
		return
	var reached_equip := await _tab_to("Equip_item_1")
	assert_true(reached_equip, "Tab reaches the pinned Equip action.")
	if not reached_equip:
		return
	await _key(KEY_ENTER)
	assert_true(_runtime.can_start_conquest())
	if not _runtime.can_start_conquest():
		return
	var live := _viewport.gui_get_focus_owner()
	assert_true(live != null and live.is_visible_in_tree() and _control("PackPopup").is_ancestor_of(live),
		"Enter on Equip keeps a live focus inside the open modal.")
	if _visible("CloseItemCard"):
		await _key(KEY_ESCAPE)
		assert_false(_visible("CloseItemCard"), "Escape dismisses the pinned card first.")
		assert_not_null(_control("PackPopup"))
	await _key(KEY_ESCAPE)
	assert_null(_control("PackPopup"))
	assert_null(_control("Equip_item_1"))
	assert_eq(_viewport.gui_get_focus_owner(), _control("MenuInventory"), "Escape returns focus to the opener.")
	_control("StartRun").grab_focus()
	await _key(KEY_ENTER)
	assert_eq(_game.app_state, MvpGame.AppState.RUNNING)
	var speed := _control("CycleSpeed")
	assert_eq(_viewport.gui_get_focus_owner(), speed)
	for scale: int in [2, 3, 4, 1]:
		await _key(KEY_ENTER)
		assert_eq(_game.time_scale, scale)
		assert_eq(_viewport.gui_get_focus_owner(), speed)
	_control("ReturnToMenu").grab_focus()
	await _key(KEY_ENTER)
	assert_eq(_game.app_state, MvpGame.AppState.MENU)
	assert_eq(_viewport.gui_get_focus_owner(), _control("StartRun"))


func test_the_final_weapon_shows_a_disabled_salvage_action() -> void:
	await _open(Vector2i(1280, 720))
	await _click("MenuInventory")
	await _pin("Item_item_2")
	await _click("OpenPackSalvage")
	assert_null(_control("PackSalvageConfirmation"), "Bronze goes on one click in the menu too.")
	await _pin("Item_item_1")
	var button := _control("OpenPackSalvage") as Button
	assert_not_null(button)
	if button != null:
		assert_true(button.is_visible_in_tree() and button.disabled)
		assert_eq(button.text, "KEEP LAST WEAPON")
	assert_false(_game.request_pack_salvage(&"item_1", &"char_1", _runtime.revision()).accepted)
	assert_eq(_runtime.inventory_ids(), [&"item_1", &"item_3"])


func test_pending_confirmation_survives_hover_or_back() -> void:
	await _open(Vector2i(1920, 1080))
	await _select_silver()
	var before := _runtime.snapshot()
	var rev := _runtime.revision()
	var bytes := _hashes()
	await _click("OpenPackSalvage")
	var token := _token()
	var move := InputEventMouseMotion.new()
	move.position = _control("Item_item_1").get_global_rect().get_center()
	move.global_position = move.position
	_viewport.push_input(move, true)
	await _settle()
	assert_eq(_token(), token)
	assert_eq(_control("PackSalvageQuote").get_meta("item_id"), "item_3")
	assert_true(_visible("CancelPackSalvage"))
	await _key(KEY_ESCAPE)
	assert_false(_visible("PackSalvageConfirmation"), "Back resolves confirmation, not the Pack or item.")
	var current: PackPopup.View = _control("PackPopup").get_meta("pack_view")
	assert_true(current.item_card.is_visible_in_tree(), "Live popup retains the pinned detail after cancel.")
	assert_eq(PackPopup.focus_anchor(_control("PackPopup"))["pinned_id"], "item_3")
	assert_false(_game.confirm_pack_salvage(token).accepted)
	assert_eq(_runtime.snapshot(), before)
	assert_eq(_runtime.revision(), rev)
	assert_eq(_hashes(), bytes)


func test_locked_silver_cannot_open_or_commit_salvage() -> void:
	await _open(Vector2i(1920, 1080))
	var quote := _game.gear_quote(&"item_3")
	assert_false(quote.is_empty())
	assert_true(_game.commit_gear(quote, &"lock"))
	await _settle()
	var before := _runtime.snapshot()
	var rev := _runtime.revision()
	var bytes := _hashes()
	await _click("MenuInventory")
	await _pin("Item_item_3")
	var action := _control("OpenPackSalvage") as Button
	assert_true(action == null or not action.is_visible_in_tree() or action.disabled)
	assert_false(_game.request_pack_salvage(&"item_3", &"char_1", rev).accepted)
	assert_false(_visible("PackSalvageConfirmation"))
	assert_eq(_runtime.snapshot(), before)
	assert_eq(_runtime.revision(), rev)
	assert_eq(_hashes(), bytes)
