extends "res://tests/integration/V101_LOOP_BOUNTY/board_rig.gd"
## The panel under real viewport input: a claim followed by a second click or Enter spends
## nothing, and the status line reports the latest command.

const MAIN := preload("res://game/presentation/mvp/mvp_main.tscn")

var _view: SubViewport
var _main: Control


func after_each() -> void:
	if is_instance_valid(_view):
		_view.free()
	super.after_each()


func _done(serial: int, template: String, target: int, progress: int) -> Dictionary:
	return {"bounty_id": "bty_%d" % serial, "template": template, "area": "area_01", "params": {},
		"progress": progress, "target": target, "state": "complete" if progress == target else "active",
		"reward": {"gold": 100, "cogs": 20}}


func _open_panel(chests: int = 0) -> MvpGame:
	var seeded := _boot(1, func(row: Dictionary) -> void:
		row["wallet"] = {"gold": "200", "cogs": "0"}
		var block: Dictionary = row["loop"]["bounties"]
		block["serial"] = 9
		block["active"] = [_done(1, "salvager", 3, 3), _done(2, "unbroken", 5, 0), _done(3, "prospector", 30, 0)]
		for number: int in range(1, chests + 1):
			block["chest_queue"].append({"chest_id": "chest_%d" % number, "band": 1, "source": "bounty"})
		block["chest_serial"] = chests)
	_close(seeded)
	var route := GDScript.new()
	route.source_code = "extends \"res://game/presentation/mvp/mvp_main.gd\"\nfunc _launch_user_args() -> PackedStringArray:\n\treturn PackedStringArray([\"--w2-reward-playtest\"])\n"
	route.reload()
	_view = SubViewport.new()
	_view.size = Vector2i(1920, 1080)
	_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(_view)
	_main = MAIN.instantiate()
	_main.set_script(route)
	_view.add_child(_main)
	await wait_process_frames(6)
	_button("OpenBounties").pressed.emit()
	await wait_process_frames(6)
	return _main.get("_game")


func _button(node_name: String) -> Button:
	for found: Node in _view.find_children(node_name, "Button", true, false):
		if not found.is_queued_for_deletion():
			return found as Button
	return null


func _mouse(at: Vector2, pressed: bool, double: bool) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed else 0
	event.position = at
	event.global_position = at
	event.pressed = pressed
	event.double_click = double
	_view.push_input(event, true)


func _click(at: Vector2, double: bool = false) -> void:
	var motion := InputEventMouseMotion.new()
	motion.position = at
	motion.global_position = at
	_view.push_input(motion, true)
	_mouse(at, true, double)
	_mouse(at, false, false)


func _enter() -> void:
	for pressed: bool in [true, false]:
		var event := InputEventKey.new()
		event.keycode = KEY_ENTER
		event.physical_keycode = KEY_ENTER
		event.pressed = pressed
		_view.push_input(event, true)


func _wallet_and_cards(game: MvpGame) -> Array:
	var block: Dictionary = _row(game)["loop"]["bounties"]
	return [_gold(game), block["serial"], block["claimed_total"],
		block["active"].map(func(card: Dictionary) -> String: return card["bounty_id"])]


func test_double_click_on_claim_claims_once_and_spends_nothing() -> void:
	if not _guard():
		return
	var game := await _open_panel()
	var gold := _gold(game)
	var at := _button("Claim_0").get_global_rect().get_center()
	_click(at)
	_click(at, true) # Before the deferred command ran.
	await wait_process_frames(6)
	var after := _wallet_and_cards(game)
	assert_eq(after, [gold + 100, 10, 1, ["bty_10", "bty_2", "bty_3"]])
	_click(at, true) # And after the panel was rebuilt under the pointer.
	await wait_process_frames(6)
	_click(at)
	await wait_process_frames(6)
	assert_eq(_wallet_and_cards(game), after)
	assert_not_null(_button("Reroll_0"), "the new card is still there to read")
	assert_ne(_button("Reroll_0").get_global_rect().get_center(), at)


func test_double_enter_on_claim_claims_once_and_spends_nothing() -> void:
	if not _guard():
		return
	var game := await _open_panel()
	var gold := _gold(game)
	_button("Claim_0").grab_focus()
	_enter()
	_enter()
	await wait_process_frames(6)
	var after := _wallet_and_cards(game)
	assert_eq(after, [gold + 100, 10, 1, ["bty_10", "bty_2", "bty_3"]])
	assert_eq(String(_view.gui_get_focus_owner().name), "Tab_bounties")
	_enter()
	await wait_process_frames(6)
	assert_eq(_wallet_and_cards(game), after)


func test_double_click_and_double_enter_on_reroll_pay_once() -> void:
	if not _guard():
		return
	var game := await _open_panel()
	var gold := _gold(game)
	var at := _button("Reroll_1").get_global_rect().get_center()
	_click(at)
	await wait_process_frames(6)
	_click(at, true)
	await wait_process_frames(6)
	assert_eq(_gold(game), gold - 25)
	_button("Reroll_2").grab_focus()
	_enter()
	await wait_process_frames(6)
	_enter()
	await wait_process_frames(6)
	assert_eq(_gold(game), gold - 50)


func test_status_line_shows_a_failed_save_and_clears_on_the_next_command_or_tab() -> void:
	if not _guard():
		return
	var game := await _open_panel()
	var status := _view.find_child("BountyStatus", true, false) as Label
	var gold := _gold(game)
	_block_saves()
	for node_name: String in ["Claim_0", "Reroll_1"]:
		status.text = ""
		_button(node_name).pressed.emit()
		await wait_process_frames(6)
		assert_eq(status.text, "Could not save. Nothing changed; try again.", node_name)
		assert_false(_button(node_name).disabled, "the command can be tried again")
	assert_eq(_gold(game), gold)
	_button("Tab_milestones").pressed.emit()
	await wait_process_frames(4)
	assert_eq(status.text, "")
	_button("Tab_bounties").pressed.emit()
	await wait_process_frames(4)
	_unblock_saves()
	_button("Claim_0").pressed.emit()
	await wait_process_frames(6)
	assert_eq(status.text, "")
	assert_eq(_gold(game), gold + 100)


func test_double_click_on_a_chest_opens_only_one() -> void:
	if not _guard():
		return
	var game := await _open_panel(3)
	var items := game._v101.inventory_ids().size()
	var at := _button("Chest_0").get_global_rect().get_center()
	_click(at)
	await wait_process_frames(6)
	_click(at, true) # The next chest now sits under the pointer.
	await wait_process_frames(6)
	assert_eq(game._v101.inventory_ids().size(), items + 1)
	assert_eq(_row(game)["loop"]["bounties"]["chest_queue"].size(), 2)


func test_opening_a_chest_from_the_keyboard_keeps_focus_on_the_next_chest() -> void:
	if not _guard():
		return
	var game := await _open_panel(2)
	var items := game._v101.inventory_ids().size()
	_button("Chest_0").grab_focus()
	_enter()
	await wait_process_frames(6)
	assert_eq(game._v101.inventory_ids().size(), items + 1)
	var owner := _view.gui_get_focus_owner()
	assert_not_null(owner, "the keyboard is not dropped")
	if owner != null:
		assert_eq(String(owner.name), "Chest_0")
	_enter()
	await wait_process_frames(6)
	assert_eq(game._v101.inventory_ids().size(), items + 2)
	owner = _view.gui_get_focus_owner()
	assert_not_null(owner, "with no chest left the keyboard goes to the tab")
	if owner != null:
		assert_eq(String(owner.name), "Tab_bounties")
