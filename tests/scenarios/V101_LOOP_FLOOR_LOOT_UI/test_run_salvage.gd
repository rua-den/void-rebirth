extends "res://tests/scenarios/V101_LOOP_FLOOR_LOOT_UI/floor_loot_rig.gd"
## Salvage from the Pack: bronze at once, Silver and Gold behind a confirmation that lives through
## a run's refreshes.


func _select_in_run(quality: String) -> void:
	await _open()
	await _start_run()
	_game.pack_quality = quality
	await _click("CombatInventory")
	await _click("Item_item_2")
	assert_true(_node("OpenPackSalvage").is_visible_in_tree())


## A kill moves the revision; an admitted drop also rebuilds the Pack.
func _kill(rebuild: bool) -> void:
	_game.revision_bump += 1
	if rebuild:
		var row: Dictionary = _game.get_read_model()["inventory"][0].duplicate()
		row["item_instance_id"] = "item_%d" % (50 + _game.revision_bump)
		_game.extra_rows.append(row)
	_game.publish()
	await _settle()


func _prompt() -> Control:
	return _node("PackSalvageConfirmation")


func test_bronze_salvages_with_one_click_in_a_run_at_the_current_revision() -> void:
	await _select_in_run("bronze")
	await _kill(false)
	var revision: int = _game.get_read_model()["profile_revision"]
	await _click("OpenPackSalvage")
	assert_eq(_game.calls, [["now", &"item_2", revision]])
	assert_null(_prompt())
	assert_null(_node("Item_item_2"))
	assert_eq(_status(), "Salvaged #2: +1 Gold, +1 Cogs.")
	assert_not_null(_node("PackPopup"), "The Pack stays open.")


func test_bronze_salvages_with_one_click_in_the_menu_at_the_quoted_revision() -> void:
	await _open()
	await _click("MenuInventory")
	await _click("Item_item_2")
	var revision := _runtime.revision()
	await _click("OpenPackSalvage")
	assert_eq(_game.calls, [["now", &"item_2", revision]])
	assert_null(_prompt())


func test_gold_asks_first_and_the_confirmation_survives_refreshes() -> void:
	await _select_in_run("gold")
	await _click("OpenPackSalvage")
	assert_not_null(_prompt())
	assert_eq(_view.gui_get_focus_owner(), _node("CancelPackSalvage"))
	var shown := _prompt().get_instance_id()
	await _kill(false)
	assert_eq(_prompt().get_instance_id(), shown, "A revision change alone rebuilds nothing.")
	await _kill(true)
	assert_not_null(_prompt())
	assert_ne(_prompt().get_instance_id(), shown, "The Pack was rebuilt.")
	assert_eq(_view.gui_get_focus_owner(), _node("CancelPackSalvage"))
	assert_string_contains((_node("PackSalvageQuote") as Label).text, "#2")
	assert_eq(String(_main.get("_inspected_item")), "item_2")
	assert_true(_game.set_paused(true).accepted)
	await _settle()
	assert_not_null(_prompt(), "Pausing is still the same run.")
	await _click("ConfirmPackSalvage")
	assert_eq(_game.calls.back(), ["confirm", 1])
	assert_null(_prompt())
	assert_null(_node("Item_item_2"))
	assert_eq(_status(), "Salvaged #2: +2 Gold, +2 Cogs.")


func test_cancel_and_escape_behave_as_in_the_menu() -> void:
	await _select_in_run("silver")
	await _click("OpenPackSalvage")
	await _key(KEY_ESCAPE)
	assert_null(_prompt())
	assert_not_null(_node("PackPopup"), "Escape closes the confirmation first.")
	await _click("OpenPackSalvage")
	await _click("CancelPackSalvage")
	assert_null(_prompt())
	assert_eq(_game.calls.map(func(call: Array) -> String: return call[0]),
		["request", "cancel", "request", "cancel"])
	await _click("OpenPackSalvage")
	await _click("PackClose")
	assert_eq(_game.calls.back(), ["cancel", 3], "Closing the Pack drops the quote.")


func test_the_confirmation_closes_when_the_item_leaves_the_pack() -> void:
	await _select_in_run("silver")
	await _click("OpenPackSalvage")
	_game.gone.append("item_2")
	_game.publish()
	await _settle()
	assert_null(_prompt())
	assert_eq(_game.calls.back(), ["cancel", 1])


func test_the_confirmation_closes_with_a_new_attempt() -> void:
	await _select_in_run("silver")
	await _click("OpenPackSalvage")
	_game.attempt_bump = 1
	_game.publish()
	await _settle()
	assert_eq(_game.calls.back(), ["cancel", 1])
	assert_null(_prompt())


func test_the_confirmation_closes_when_the_run_ends() -> void:
	await _select_in_run("silver")
	await _click("OpenPackSalvage")
	_game.forced_state = "FAILED"
	_game.publish()
	await _settle()
	assert_null(_prompt())
	assert_eq(_game.calls.back(), ["cancel", 1])
