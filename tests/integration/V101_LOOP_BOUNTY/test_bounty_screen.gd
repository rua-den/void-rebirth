extends "res://tests/integration/V101_LOOP_BOUNTY/board_rig.gd"
## P1-WP09/WP10 panel through the real menu: the entry, live commands and focus. Also an old
## save without the loop blocks, loaded by the real runtime.

const MAIN := preload("res://game/presentation/mvp/mvp_main.tscn")

var _main: Control


func after_each() -> void:
	var layer := get_tree().root.get_node_or_null("BountyLayer")
	if layer != null:
		layer.free()
	if is_instance_valid(_main):
		_main.free()
	super.after_each()


func _find(node_name: String) -> Button:
	for found: Node in get_tree().root.find_children(node_name, "Button", true, false):
		if not found.is_queued_for_deletion():
			return found as Button
	return null


func _open_menu() -> void:
	var route := GDScript.new()
	route.source_code = "extends \"res://game/presentation/mvp/mvp_main.gd\"\nfunc _launch_user_args() -> PackedStringArray:\n\treturn PackedStringArray([\"--w2-reward-playtest\"])\n"
	route.reload()
	_main = MAIN.instantiate()
	_main.set_script(route)
	get_tree().root.add_child(_main)
	await wait_process_frames(6)


func test_panel_opens_with_real_cards_rerolls_only_with_gold_and_closes_back_to_its_button() -> void:
	if not _guard():
		return
	await _open_menu()
	var entry := _find("OpenBounties")
	assert_not_null(entry)
	var slot := entry.get_parent() as Control
	assert_eq(String(slot.name), "BountiesSlot", "the entry sits in its reserved menu slot")
	assert_true(slot.visible, "a filled slot shows itself")
	entry.pressed.emit()
	await wait_process_frames(6)
	var game: MvpGame = _main.get("_game")
	var cards: Array = game.get_read_model()["bounty_board"]["cards"]
	assert_eq(cards.size(), 3, "a character that never ran gets cards on first open")
	for index: int in 3:
		assert_not_null(_find("Reroll_%d" % index))
		assert_true(_find("Reroll_%d" % index).disabled, "no gold")
		assert_null(_find("Claim_%d" % index))
	var screen := get_tree().root.get_node("BountyLayer/BountyScreen") as Control
	assert_true(screen.is_ancestor_of(get_viewport().gui_get_focus_owner()))
	_find("Tab_milestones").pressed.emit()
	await wait_process_frames(4)
	assert_not_null(screen.find_child("MilestoneGrid", true, false))
	var escape := InputEventKey.new()
	escape.keycode = KEY_ESCAPE
	escape.pressed = true
	get_viewport().push_input(escape)
	await wait_process_frames(4)
	assert_null(get_tree().root.get_node_or_null("BountyLayer"))
	assert_eq(get_viewport().gui_get_focus_owner(), _find("OpenBounties"))


func test_an_old_save_without_loop_blocks_opens_and_draws_its_first_board() -> void:
	if not _guard():
		return
	DirAccess.make_dir_recursive_absolute(DIRECTORY)
	var file := FileAccess.open(DIRECTORY + "profile.json", FileAccess.WRITE)
	file.store_string(FileAccess.get_file_as_string("res://tests/integration/V101_LOOP_SAVE/fixtures/v2_warden_cleared.json"))
	file.close()
	var runtime := V101W2RewardComposer.create_approved(ValidationResult.new())
	var game := MvpGame.new(null, AreaCatalog.live(), null, Callable(), runtime)
	_games.append(game)
	game.host_loop()
	assert_true(game.initialize().has_profile(), game.last_message)
	var model := game.get_read_model()
	assert_eq(model["bounty_board"]["cards"], [])
	assert_eq(model["bounty_board"]["claimed_total"], 0)
	assert_true(game.bounty_command(&"draw", "", game._v101.selected_id(), game._v101.revision()).accepted,
		game.last_message)
	assert_eq(game.get_read_model()["bounty_board"]["cards"].size(), 3)
	assert_eq(_stored_row(game)["loop"]["bounties"]["active"][0]["template"], "armory_trial")
