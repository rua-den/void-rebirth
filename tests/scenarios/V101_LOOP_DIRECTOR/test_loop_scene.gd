extends "res://tests/integration/V101_LOOP_DIRECTOR/loop_rig.gd"
## The real scene on the real launch route: HUD state, countdown, banner buttons and settings
## through the pressed controls. The banner uses the data-joined two-area catalog.

const MAIN := preload("res://game/presentation/mvp/mvp_main.tscn")
const LoopPanel = preload("res://game/presentation/hud/loop_panel.gd")
const ViewModel = preload("res://game/presentation/hud/loop_view_model.gd")


class RouteMain extends "res://game/presentation/mvp/mvp_main.gd":
	func _launch_user_args() -> PackedStringArray:
		return PackedStringArray()

	func _launch_engine_args() -> PackedStringArray:
		return PackedStringArray()


var _main: Control


func _launch() -> MvpGame:
	_main = MAIN.instantiate() as Control
	_main.set_script(RouteMain)
	add_child_autofree(_main)
	var game: MvpGame = _main.get("_game")
	_main.set_process(false)
	game.clock().set_process(false)
	await wait_process_frames(2)
	return game


func _button(node_name: String) -> Button:
	for node: Node in _main.find_children(node_name, "Button", true, false):
		if not node.is_queued_for_deletion():
			return node as Button
	return null


func _press(node_name: String) -> void:
	var button := _button(node_name)
	assert_not_null(button, node_name)
	if button == null:
		return
	assert_true(button.is_visible_in_tree() and not button.disabled, node_name + " usable")
	button.pressed.emit()
	await wait_process_frames(2)


func _status_text() -> String:
	_main.call("_process", 0.3)
	var label := _main.find_child("LoopStatus", true, false) as Label
	return label.text if label != null and label.is_visible_in_tree() else ""


func test_launch_route_shows_state_countdown_cancel_and_settings() -> void:
	if not _guard():
		return
	var game := await _launch()
	assert_not_null(game.loop, "The product route hosts the Director.")
	assert_eq(game.app_state, MvpGame.AppState.MENU)
	assert_eq(_status_text(), "")
	await _press("OpenLoopSettings")
	var card := _main.find_child("LoopSettings", true, false) as Control
	assert_true(card.is_visible_in_tree(), "Reachable from the menu.")
	await _press("LoopRetryMore")
	assert_eq(game.loop.settings().retry_limit, 3)
	(_button("LoopToggle_auto_advance") as Button).button_pressed = false
	await wait_process_frames(2)
	assert_false(game.loop.settings().auto_advance)
	assert_eq(_button("LoopToggle_auto_advance").text, "OFF")
	await _press("LoopSettingsClose")
	assert_false(card.visible)
	assert_true(game.equip(&"item_1", game._v101.revision()).accepted)
	await wait_process_frames(2)
	await _press("StartRun")
	assert_eq(game.app_state, MvpGame.AppState.RUNNING)
	# The bare "Auto run" chip is hidden in a plain conquest (screen polish, round 4).
	assert_eq(_status_text(), "")
	await _press("OpenLoopSettings")
	assert_true(card.is_visible_in_tree(), "Reachable from combat.")
	await _press("LoopRetryLess")
	assert_eq(game.loop.settings().retry_limit, 2)
	_main.call("_unhandled_key_input", _cancel_key())
	assert_false(card.visible, "Escape closes the card.")
	_die(game)
	assert_eq(_status_text(), "Retrying in 3 s  ·  retry 1 of 2")
	assert_not_null(_button("RetryWave"), "The manual button stays.")
	await _press("LoopCancelRetry")
	assert_eq(_status_text(), "Auto run stopped")
	_main.call("_process", 4.0)
	assert_eq(game.app_state, MvpGame.AppState.FAILED)
	await _press("RetryWave")
	assert_eq(game.app_state, MvpGame.AppState.RUNNING)
	_die(game)
	for frame: int in 16:
		_main.call("_process", 0.25)
	assert_eq(game.app_state, MvpGame.AppState.RUNNING, "The scene's frames drive the retry.")
	await _press("ReturnToMenu")
	assert_eq(game.app_state, MvpGame.AppState.MENU)
	assert_eq(_status_text(), "")


func test_a_refused_plan_shows_the_plain_sentence_in_the_message_line() -> void:
	if not _guard():
		return
	var game := await _launch()
	assert_true(game.equip(&"item_1", game._v101.revision()).accepted)
	await wait_process_frames(2)
	await _press("StartRun")
	var command := game.loop.farm_command()
	command["area"] = &"area_09"
	game._run_loop_command(command)
	_main.call("_process", 0.0)
	var shown: String = (_main.get("_status") as Label).text
	assert_eq(shown, "Area 09 is not available yet.") # The message line humanizes a bare id.


## The bottom line once any short action feedback has run out.
func _bottom_text() -> String:
	_main.set("_feedback_expires_msec", 0)
	_main.call("_process", 0.0)
	return (_main.get("_status") as Label).text


func _drive_until_running(game: MvpGame) -> void:
	for frame: int in 40:
		if game.app_state == MvpGame.AppState.RUNNING:
			break
		_main.call("_process", 0.25)
	assert_eq(game.app_state, MvpGame.AppState.RUNNING)


func _equip_and_start() -> MvpGame:
	var game := await _launch()
	assert_true(game.equip(&"item_1", game._v101.revision()).accepted)
	await wait_process_frames(2)
	await _press("StartRun")
	return game


func test_the_defeat_line_matches_each_state_and_leaves_on_every_restart() -> void:
	if not _guard():
		return
	var game := await _equip_and_start()
	_die(game)
	assert_eq(_bottom_text(), "Run failed. It restarts by itself; RETRY starts now.")
	_drive_until_running(game)
	assert_eq(_bottom_text(), "", "Automatic retry.")
	_die(game)
	await _press("LoopCancelRetry")
	assert_eq(_status_text(), "Auto run stopped")
	assert_eq(_bottom_text(), "Run failed. Press RETRY, or Return to menu.")
	await _press("RetryWave")
	assert_eq(_bottom_text(), "", "RETRY button.")
	game.set_loop_settings({"retry_limit": 0, "fallback_mode": "stay_menu"})
	_die(game)
	assert_eq(_status_text(), "Get stronger, then push on")
	assert_eq(_bottom_text(), "Run failed. Press RETRY, or Return to menu to change gear.")
	await _press("ReturnToMenu")
	await _press("StartRun")
	assert_false(_bottom_text().contains("Run failed"), "START after a stopped run.")


func test_a_farm_restart_clears_the_defeat_line() -> void:
	if not _guard():
		return
	var game := await _launch()
	assert_true(game.equip(&"item_1", game._v101.revision()).accepted)
	var candidate := game._v101.snapshot()
	_area_01_cleared(candidate["characters"][String(game._v101.selected_id())])
	_main.set("_quit_checkpointed", true)
	assert_true(game.profile_store.save_snapshot(SaveSnapshot.create(candidate)).succeeded())
	_main.free()
	game = await _launch()
	await _press("StartRun")
	assert_true(game.director.run.farm)
	_die(game)
	assert_string_contains(_status_text(), "Farm restarts in")
	_drive_until_running(game)
	assert_false(_bottom_text().contains("Run failed"))


func test_settings_on_is_filled_gold_and_off_is_hollow_even_with_focus() -> void:
	if not _guard():
		return
	await _launch()
	await _press("OpenLoopSettings")
	for key: String in ["auto_advance", "resume_on_launch"]:
		var toggle := _button("LoopToggle_" + key)
		var on := key == "auto_advance"
		toggle.grab_focus()
		await wait_process_frames(2)
		assert_eq(toggle.text, "ON" if on else "OFF")
		for state: String in ["normal", "hover", "pressed", "hover_pressed"]:
			var box := toggle.get_theme_stylebox(state) as StyleBoxFlat
			assert_eq(box.bg_color, VoidTokens.GOLD if on else Color.TRANSPARENT, key + " " + state)
		var ring := toggle.get_theme_stylebox("focus") as StyleBoxFlat
		assert_eq(ring.bg_color.a, 0.0, "Focus only outlines.")
		assert_gt(ring.get_border_width_min(), 0, "Focus stays visible.")
	(_button("LoopToggle_auto_advance") as Button).button_pressed = false
	await wait_process_frames(2)
	var off := _button("LoopToggle_auto_advance").get_theme_stylebox("normal") as StyleBoxFlat
	assert_eq(off.bg_color, Color.TRANSPARENT)


func _cancel_key() -> InputEventKey:
	var event := InputEventKey.new()
	event.keycode = KEY_ESCAPE
	event.physical_keycode = KEY_ESCAPE
	event.pressed = true
	return event


func test_banner_offers_go_and_stay_and_the_chip_after_it() -> void:
	if not _guard():
		return
	var game := _fresh(_two_areas(), 30, _boss_next)
	_start(game)
	assert_true(_win_until(game, func() -> bool: return _mode(game) == MODE.ADVANCE_BANNER))
	var panel: LoopPanel = LoopPanel.new()
	add_child_autofree(panel)
	panel.go_pressed.connect(func(scope): assert_true(game.loop_go(scope).accepted))
	panel.stay_pressed.connect(func(scope): assert_true(game.loop_stay(scope).accepted))
	var refresh := func() -> void: panel.update(game.get_read_model(), false)
	refresh.call()
	var status := panel.find_child("LoopStatus", true, false) as Label
	var go := panel.find_child("LoopGo", true, false) as Button
	var stay := panel.find_child("LoopStay", true, false) as Button
	assert_eq(status.text, "Hollow Marsh is open  ·  advancing in 10 s")
	assert_eq(go.text, "GO TO HOLLOW MARSH")
	assert_true(go.visible and stay.visible)
	panel.update(game.get_read_model(), true)
	assert_false((panel.find_child("LoopStrip", true, false) as Control).visible, "Hidden under the Pack.")
	refresh.call()
	stay.pressed.emit()
	refresh.call()
	# V101-D119: the farm's status and its way onward moved to the centre plate.
	assert_false((panel.find_child("LoopStrip", true, false) as Control).visible, "No strip while farming.")
	var farm := ViewModel.status(game.get_read_model())
	assert_eq([farm.text, farm.go], ["Auto farm", "GO TO HOLLOW MARSH"])
	assert_true(game.loop_go(game.get_read_model()["loop"]["scope"]).accepted)
	farm = ViewModel.status(game.get_read_model())
	assert_eq([farm.text, farm.go], ["Advancing to Hollow Marsh after this farm cycle", ""])


## A death with the combat Pack open closes it, so the countdown and CANCEL stay in view.
func test_death_with_the_pack_open_shows_the_countdown_and_a_modest_retry_button() -> void:
	if not _guard():
		return
	var game := await _launch()
	assert_true(game.equip(&"item_1", game._v101.revision()).accepted)
	await wait_process_frames(2)
	await _press("StartRun")
	await _press("CombatInventory")
	assert_true(_main.get("_inventory_open"))
	_die(game)
	await wait_process_frames(3)
	assert_false(_main.get("_inventory_open"))
	assert_eq(_status_text(), "Retrying in 3 s  ·  retry 1 of 2")
	assert_true(_button("LoopCancelRetry").is_visible_in_tree())
	var retry := _button("RetryWave")
	assert_eq(retry.get_theme_constant("icon_max_width"), 28)
	assert_lt(retry.size.y, 90.0)


func test_view_model_wording_for_each_state() -> void:
	var loop := {"mode": "FARM", "retry_farm": false, "retry_ticks_left": 0, "death_streak": 3,
		"banner_ticks_left": 0, "go_requested": false, "go_available": false, "target_name": "",
		"hint_id": "get_stronger", "settings": {"retry_limit": 2, "auto_advance": true}}
	var model := {"app_state": "RUNNING", "loop": loop}
	assert_eq(ViewModel.status(model).text, "Auto farm  ·  get stronger, then push on")
	loop.mode = "RETRY_COUNTDOWN"
	loop.retry_farm = true
	loop.retry_ticks_left = 61
	assert_eq(ViewModel.status(model).text, "Farm restarts in 2 s")
	assert_true(ViewModel.status(model).cancel)
	loop.mode = "CONQUEST"
	assert_eq(ViewModel.status(model).text, "Auto run  ·  deaths on this wave: 3")
	loop.mode = "BOSS_REMATCH"
	assert_eq(ViewModel.status(model).text, "Boss rematch")
	assert_false(ViewModel.status({"app_state": "MENU", "loop": loop}).visible)
	assert_false(ViewModel.status({"app_state": "RUNNING"}).visible)


func test_only_redundant_farm_status_moves_to_wave_plate() -> void:
	var loop := {"mode": "FARM", "settings": {}, "go_requested": false, "go_available": false}
	var model := {"app_state": "PLAYING", "run_mode": "FARM", "loop": loop}
	assert_false(ViewModel.status(model).visible)
	loop["hint_id"] = "get_stronger"
	assert_true(ViewModel.status(model).visible)
	loop["hint_id"] = ""
	loop["go_available"] = true
	assert_true(ViewModel.status(model).visible)
	loop["go_available"] = false
	loop["go_requested"] = true
	assert_true(ViewModel.status(model).visible)


func test_guide_dismiss_and_replay_are_session_only() -> void:
	if not _guard():
		return
	var game := await _launch()
	var before := game.get_read_model().duplicate(true)
	var button := _button("SessionGuide")
	assert_not_null(button)
	if button == null:
		return
	if button.text == "Guide":
		await _press("SessionGuide")
	assert_eq(button.text, "Dismiss tips")
	await _press("SessionGuide")
	_main.call("_refresh", game.get_read_model(), true)
	await wait_process_frames(2)
	assert_eq(_button("SessionGuide").text, "Replay tips")
	await _press("SessionGuide")
	assert_eq(_button("SessionGuide").text, "Dismiss tips")
	assert_eq(game.get_read_model()["profile_revision"], before["profile_revision"])
	assert_eq(game.app_state, MvpGame.AppState.MENU)
	await _press("OpenLoopSettings")
	_main.get("_loop_panel").close_settings()
	assert_true(_button("OpenLoopSettings").has_focus())


func test_guide_uses_committed_facts_and_yields_to_tells() -> void:
	var guide := preload("res://game/presentation/mvp/session_guide.gd").new()
	var model := {"app_state": "MENU", "selected_character_id": "a"}
	guide.begin(model, false)
	assert_eq(guide.hint(model, false), "")
	guide.begin(model, true)
	assert_string_contains(guide.hint(model, false), "PACK")
	model.merge({"can_start": true, "weapon_family": "sword", "area_name": "Rust"})
	assert_string_contains(guide.hint(model, false), "Rust")
	model["app_state"] = "RUNNING"
	model["w2_weapon_active"] = {"ready": false}
	assert_string_contains(guide.hint(model, false), "Q")
	model["floor_loot"] = [{}]
	assert_string_contains(guide.hint(model, true), "Pick Up All")
	model["boss"] = {"present": true}
	assert_eq(guide.hint(model, true), "")
	model["selected_character_id"] = "b"
	assert_eq(guide.caption(model), "Guide")
