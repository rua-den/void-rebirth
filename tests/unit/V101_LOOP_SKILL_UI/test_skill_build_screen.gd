extends GutTest
## W3-13: the screen in a SubViewport: commands, refusal, focus order, fit at both sizes.

const Screen = preload("res://game/presentation/screens/skill_build/skill_build_screen.gd")
const Model = preload("res://game/presentation/screens/skill_build/skill_build_model.gd")
const Widgets = preload("res://game/presentation/ui/shared/ui_widgets.gd")
const Fixtures = preload("res://tests/unit/V101_LOOP_SKILL_UI/test_skill_build_model.gd")
const Transaction = preload("res://game/application/skills/skill_loadout_transaction.gd")
const LONG_NOTICE: String = "Your progress could not be saved, so the change was not applied. " \
	+ "Free some disk space and try again."
const SIZES: Array[Vector2i] = [Vector2i(1280, 720), Vector2i(1920, 1080)]
const LEARNED: Dictionary = {"warrior_war_cry": 3, "warrior_iron_skin": 2, "warrior_whirl": 1,
	"warrior_rending_slash": 3, "warrior_earthsplitter": 1}
const SLOTTED: Array = ["warrior_rending_slash", "warrior_whirl"]

var _view: SubViewport
var _opener: Button
var _commands: Array = []
var _applied: Array = []
var _now: Array = [0]


func before_each() -> void:
	_commands = []
	_applied = []


func after_each() -> void:
	if is_instance_valid(_view):
		_view.free()
	_view = null


func _open(build: Dictionary, size: Vector2i = SIZES[0], reduced: bool = false) -> Control:
	after_each()
	_view = SubViewport.new()
	_view.size = size
	_view.disable_3d = true
	add_child(_view)
	_opener = Button.new()
	_view.add_child(_opener)
	var widgets := Widgets.new()
	widgets.reduced_skill_effects = reduced
	var layer := Screen.open(_opener, build, widgets)
	var screen := Screen.screen_of(layer)
	screen.skill_command.connect(func(operation: StringName, id: StringName, slot: int) -> void:
		_commands.append([operation, id, slot]))
	screen.loadout_apply.connect(func(slots: Array, revision: int) -> void: _applied.append([slots, revision]))
	await wait_frames(3)
	return screen


func _find(screen: Control, node_name: String) -> Node:
	return screen.find_child(node_name, true, false)


func _focused() -> Control:
	return _view.gui_get_focus_owner()


func _action(action: String) -> void:
	var event := InputEventAction.new()
	event.action = action
	event.pressed = true
	_view.push_input(event)
	var release := event.duplicate() as InputEventAction
	release.pressed = false
	_view.push_input(release)


func _warrior_50() -> Dictionary:
	return Fixtures.build("warrior", 50, 8, LEARNED, SLOTTED)


func test_commands_are_emitted_and_nothing_changes_until_the_next_model() -> void:
	var screen := await _open(Fixtures.build("warrior", 31, 1))
	screen.select(&"warrior_war_cry")
	var upgrade := _find(screen, "Upgrade") as Button
	assert_eq(upgrade.text, "Learn (1 SP)")
	assert_true((_find(screen, "SetSlot1") as Button).disabled, "not learned yet")
	var before: Dictionary = screen.projection().duplicate(true)
	upgrade.pressed.emit()
	assert_eq(_commands, [[&"learn", &"warrior_war_cry", -1]])
	assert_eq(screen.projection(), before)
	assert_eq(upgrade.text, "Learn (1 SP)", "a refused command changes nothing")
	screen.show_build(Fixtures.build("warrior", 31, 0, {"warrior_war_cry": 1}))
	assert_eq(upgrade.text, "Rank up (1 SP)")
	assert_true(upgrade.disabled)
	assert_eq((_find(screen, "UpgradeReason") as Label).text, "Needs 1 SP, you have 0")
	assert_eq(screen.selected_skill(), &"warrior_war_cry")
	(_find(screen, "SetSlot1") as Button).pressed.emit()
	(_find(screen, "ClearSlot1") as Button).pressed.emit()
	assert_eq(_commands, [[&"learn", &"warrior_war_cry", -1]], "outside Edit, slots emit nothing")
	assert_eq(_applied, [])


## A level 35 Warrior with 5 points and an owner that answers inside the press, as the game
## does. `_now` is the screen's clock.
func _open_buying(refuse: Array = [false]) -> Control:
	var learned: Dictionary = {}
	var screen := await _open(Fixtures.build("warrior", 35, 5, learned))
	_now = [1000]
	screen.set("clock_msec", func() -> int: return _now[0])
	screen.skill_command.connect(func(operation: StringName, id: StringName, _slot: int) -> void:
		if refuse[0] or operation not in [&"learn", &"rank_up"]:
			return
		learned[String(id)] = int(learned.get(String(id), 0)) + 1
		var points := 5
		for rank: int in learned.values():
			points -= rank
		screen.show_build(Fixtures.build("warrior", 35, points, learned)))
	screen.select(&"warrior_war_cry")
	await wait_frames(2)
	return screen


func _double_click(control: Control) -> void:
	var at := control.get_global_rect().get_center()
	for second: bool in [false, true]:
		for pressed: bool in [true, false]:
			var event := InputEventMouseButton.new()
			event.button_index = MOUSE_BUTTON_LEFT
			event.pressed = pressed
			event.double_click = second and pressed
			event.position = at
			event.global_position = at
			_view.push_input(event)


func _click(at: Vector2) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = pressed
		event.position = at
		event.global_position = at
		_view.push_input(event)


func test_a_mouse_double_click_buys_one_rank() -> void:
	var screen := await _open_buying()
	_double_click(_find(screen, "Upgrade") as Button)
	assert_eq(_commands, [[&"learn", &"warrior_war_cry", -1]])


func test_enter_twice_buys_one_rank_and_keeps_focus_and_button() -> void:
	var screen := await _open_buying()
	var upgrade := _find(screen, "Upgrade") as Button
	upgrade.grab_focus()
	_action("ui_accept")
	_action("ui_accept")
	assert_eq(_commands.size(), 1)
	assert_eq([upgrade.text, upgrade.disabled, _focused() == upgrade], ["Rank up (1 SP)", false, true])


func test_the_next_rank_is_bought_after_400_ms() -> void:
	var screen := await _open_buying()
	var upgrade := _find(screen, "Upgrade") as Button
	upgrade.pressed.emit()
	upgrade.pressed.emit() # The same frame.
	assert_eq(_commands.size(), 1)
	_now[0] += 399
	upgrade.pressed.emit()
	assert_eq(_commands.size(), 1, "399 ms")
	_now[0] += 1
	upgrade.pressed.emit()
	assert_eq(_commands[-1], [&"rank_up", &"warrior_war_cry", -1])
	assert_eq(_commands.size(), 2, "400 ms")
	upgrade.pressed.emit()
	assert_eq(_commands.size(), 2, "the second rank starts its own wait")


func test_the_wait_covers_another_selection_but_not_loadout_apply() -> void:
	var screen := await _open_buying()
	var upgrade := _find(screen, "Upgrade") as Button
	upgrade.pressed.emit()
	screen.select(&"warrior_rending_slash")
	upgrade.pressed.emit()
	assert_eq(_commands.size(), 1, "another skill, same wait")
	_press(screen, "EditLoadout")
	_press(screen, "Card_warrior_war_cry")
	_press(screen, "SetSlot1")
	_press(screen, "ApplyLoadout")
	assert_eq(_applied, [[["warrior_war_cry"], 4]])
	screen.show_build(Fixtures.build("warrior", 35, 4, {"warrior_war_cry": 1}, ["warrior_war_cry"]))
	screen.finish_loadout_apply(true)
	_press(screen, "EditLoadout")
	_press(screen, "ClearSlot1")
	_press(screen, "ApplyLoadout")
	assert_eq(_applied[-1], [[], 4], "clearing the last slot applies an empty array")
	assert_eq(_commands, [[&"learn", &"warrior_war_cry", -1]])


func test_a_refused_upgrade_starts_no_wait() -> void:
	var refuse: Array = [true]
	var screen := await _open_buying(refuse)
	var upgrade := _find(screen, "Upgrade") as Button
	upgrade.pressed.emit()
	screen.show_build(Fixtures.build("warrior", 35, 5))
	screen.show_notice(LONG_NOTICE)
	refuse[0] = false
	upgrade.pressed.emit()
	assert_eq(_commands.size(), 2)
	assert_eq(upgrade.text, "Rank up (1 SP)")


func test_refund_note_points_and_empty_slots_are_visible() -> void:
	var screen := await _open(Fixtures.build("warrior", 31, 1))
	assert_eq((_find(screen, "RefundNote") as Label).text, "Skill points can be refunded for gold in the menu")
	assert_eq(((_find(screen, "PointsChip").get_child(0)) as Label).text, "Skill points: 1")
	assert_eq((_find(screen, "Loadout1") as Label).text, "1: Empty")
	assert_eq((_find(screen, "Loadout2") as Label).text, "2: Empty")


func test_non_warrior_shows_banked_points_and_no_active_learn() -> void:
	var screen := await _open(Fixtures.build("archer", 45, 15, {}, [], []))
	assert_eq(((_find(screen, "PointsChip").get_child(0)) as Label).text, "Skill points: 15")
	for node: SkillNodeDef in V101SkillCatalog.for_class(&"archer"):
		if node.kind == SkillNodeDef.CORE:
			continue
		screen.select(node.skill_id)
		assert_true((_find(screen, "Upgrade") as Button).disabled, String(node.skill_id))
		assert_eq((_find(screen, "UpgradeReason") as Label).text, "Not available yet")
	(_find(screen, "Upgrade") as Button).pressed.emit()
	assert_eq(_commands, [])


func _enabled(screen: Control) -> Array:
	return screen.find_children("*", "Button", true, false).filter(
		func(node: Node) -> bool: return not (node as Button).disabled)


func test_tab_reaches_every_card_clear_and_close_during_edit() -> void:
	var screen := await _open(_warrior_50())
	_press(screen, "EditLoadout")
	var seen: Dictionary = {}
	for _step: int in 30:
		seen[_focused()] = true
		_action("ui_focus_next")
	for node: Node in screen.find_children("Card_*", "Button", true, false):
		assert_true(seen.has(node), String(node.name))
	for node_name: String in ["SetSlot1", "SetSlot2", "ClearSlot1", "ClearSlot2", "CancelLoadout", "CloseSkillBuild"]:
		assert_true(seen.has(_find(screen, node_name)), node_name)


func _press(screen: Control, node_name: String) -> void:
	(_find(screen, node_name) as Button).pressed.emit()


func _names(screen: Control) -> Array:
	return [(_find(screen, "Loadout1") as Label).text, (_find(screen, "Loadout2") as Label).text]


func test_keyboard_swap_apply_and_refusal_keep_saved_slots_until_new_model() -> void:
	var build := _warrior_50()
	var screen := await _open(build)
	(_find(screen, "EditLoadout") as Button).grab_focus()
	_action("ui_accept")
	(_find(screen, "Card_warrior_whirl") as Button).grab_focus()
	_action("ui_accept")
	assert_eq(_focused(), _find(screen, "SetSlot1"))
	assert_eq((_focused() as Button).theme_type_variation, &"SelectedButton")
	_action("ui_accept")
	assert_eq(_names(screen), ["1: Whirl", "2: Rending Slash"])
	assert_eq(screen.projection()["loadout"], SLOTTED)
	(_find(screen, "ApplyLoadout") as Button).grab_focus()
	_action("ui_accept")
	_press(screen, "ApplyLoadout")
	var reversed := ["warrior_whirl", "warrior_rending_slash"]
	assert_eq(_applied, [[reversed, 4]], "one request even if pressed twice")
	assert_eq(_commands, [], "single-slot commands never implement a swap")
	screen.finish_loadout_apply(false)
	screen.show_notice(LONG_NOTICE)
	assert_eq(screen.projection()["loadout"], SLOTTED)
	assert_eq(_names(screen), ["1: Whirl", "2: Rending Slash"], "same-revision failure is retryable")
	_press(screen, "ApplyLoadout")
	assert_eq(_applied, [[reversed, 4], [reversed, 4]])
	var accepted := build.duplicate(true)
	accepted["revision"] = 5
	accepted["loadout"] = reversed
	screen.show_build(accepted)
	screen.finish_loadout_apply(true)
	assert_eq(screen.projection()["loadout"], reversed)
	assert_true((_find(screen, "EditLoadout") as Button).visible)
	assert_eq(_names(screen), ["1: Whirl", "2: Rending Slash"])
	assert_eq(build["loadout"], SLOTTED)


func test_click_replaces_clears_compacts_and_escape_discards() -> void:
	var screen := await _open(_warrior_50())
	_press(screen, "EditLoadout")
	await wait_frames(2)
	_click((_find(screen, "Card_warrior_war_cry") as Button).get_global_rect().get_center())
	_click((_find(screen, "SetSlot1") as Button).get_global_rect().get_center())
	assert_eq(_names(screen), ["1: War Cry", "2: Whirl"])
	_press(screen, "ClearSlot1")
	assert_eq(_names(screen), ["1: Whirl", "2: Empty"])
	_press(screen, "SetSlot1")
	assert_true((_find(screen, "SetSlot2") as Button).disabled, "moving to an empty second slot leaves a gap")
	_press(screen, "SetSlot2")
	assert_eq(_names(screen), ["1: Whirl", "2: Empty"])
	_press(screen, "Card_warrior_iron_skin")
	_press(screen, "Card_warrior_maelstrom")
	_press(screen, "SetSlot2")
	assert_eq(_names(screen), ["1: Whirl", "2: Empty"], "passive and locked skills cannot be selected")
	_action("ui_cancel")
	assert_eq(_names(screen), ["1: Rending Slash", "2: Whirl"])
	assert_not_null(_view.get_node_or_null(Screen.LAYER_NAME))
	assert_eq(_applied, [])


func test_clicking_an_ineligible_card_disarms_the_previously_picked_active() -> void:
	var screen := await _open(_warrior_50())
	_press(screen, "EditLoadout")
	await wait_frames(2)
	for rejected: String in ["warrior_iron_skin", "warrior_maelstrom"]:
		_click((_find(screen, "Card_warrior_war_cry") as Button).get_global_rect().get_center())
		_click((_find(screen, "Card_" + rejected) as Button).get_global_rect().get_center())
		assert_eq(screen.selected_skill(), StringName(rejected), "the ineligible card is shown")
		_click((_find(screen, "SetSlot1") as Button).get_global_rect().get_center())
		assert_eq(_names(screen), ["1: Rending Slash", "2: Whirl"], "do not equip the previously picked skill")
		assert_true((_find(screen, "ApplyLoadout") as Button).disabled)
	assert_eq(_applied, [])


func test_invalid_keyboard_pick_and_drag_cannot_leave_an_armed_empty_slot() -> void:
	var screen := await _open(Fixtures.build("warrior", 31, 0, {"warrior_war_cry": 1}, []))
	_press(screen, "EditLoadout")
	await wait_frames(2)
	var valid := _find(screen, "Card_warrior_war_cry") as Button
	var locked := _find(screen, "Card_warrior_whirl") as Button
	var first := _find(screen, "SetSlot1") as Button
	for use_drag: bool in [false, true]:
		valid.grab_focus()
		_action("ui_accept")
		assert_false(first.disabled, "a real learned active enables the empty destination")
		if use_drag:
			_drag(locked.get_global_rect().get_center(), first.get_global_rect().get_center())
		else:
			locked.grab_focus()
			_action("ui_accept")
		assert_true(first.disabled, "an ineligible source cannot leave a previous destination armed")
		_click(first.get_global_rect().get_center())
		assert_eq(_names(screen), ["1: Empty", "2: Empty"])
	assert_eq(screen.projection()["loadout"], [])
	assert_eq(_applied, [])


func test_dirty_edit_blocks_tab_changes_until_explicit_cancel() -> void:
	var screen := await _open(_warrior_50())
	var destinations: Array = []
	screen.navigation_requested.connect(func(target: StringName) -> void: destinations.append(target))
	_press(screen, "EditLoadout")
	_press(screen, "ClearSlot1")
	assert_true((_find(screen, "SkillTab_stash") as Button).disabled)
	_press(screen, "SkillTab_stash")
	assert_eq(destinations, [])
	_press(screen, "CancelLoadout")
	_press(screen, "SkillTab_stash")
	_press(screen, "SkillTab_pack")
	assert_eq(destinations, [&"stash", &"pack"])


func test_revision_and_character_changes_discard_dirty_drafts() -> void:
	var saved := _warrior_50()
	saved["character_id"] = "char_1"
	var screen := await _open(saved)
	_press(screen, "EditLoadout")
	_press(screen, "ClearSlot1")
	screen.show_build(saved)
	assert_eq(_names(screen), ["1: Whirl", "2: Empty"], "unchanged model keeps draft")
	var newer := saved.duplicate(true)
	newer["revision"] = 5
	screen.show_build(newer)
	assert_eq(_names(screen), ["1: Rending Slash", "2: Whirl"])
	assert_string_contains(_noticed(screen), "saved build changed")
	_press(screen, "ApplyLoadout")
	_press(screen, "EditLoadout")
	_press(screen, "ClearSlot1")
	newer["character_id"] = "char_2"
	screen.show_build(newer)
	assert_eq(_names(screen), ["1: Rending Slash", "2: Whirl"], "identity changed even with equal revision")
	assert_eq(_noticed(screen), "")
	_press(screen, "ApplyLoadout")
	assert_eq(_applied, [])


func _drag(from: Vector2, to: Vector2) -> void:
	var press := InputEventMouseButton.new()
	press.position = from
	press.global_position = from
	press.button_index = MOUSE_BUTTON_LEFT
	press.pressed = true
	_view.push_input(press)
	var move := InputEventMouseMotion.new()
	move.button_mask = MOUSE_BUTTON_MASK_LEFT
	move.position = to
	move.global_position = to
	move.relative = to - from
	_view.push_input(move)
	move.relative = Vector2.ZERO
	_view.push_input(move)
	var release := press.duplicate() as InputEventMouseButton
	release.position = to
	release.global_position = to
	release.pressed = false
	_view.push_input(release)


func test_drag_rejects_a_gap_then_accepts_the_first_slot() -> void:
	var screen := await _open(Fixtures.build("warrior", 31, 0, {"warrior_war_cry": 1}))
	_press(screen, "EditLoadout")
	await wait_frames(2)
	var card := (_find(screen, "Card_warrior_war_cry") as Button).get_global_rect().get_center()
	var first := (_find(screen, "SetSlot1") as Button).get_global_rect().get_center()
	var second := (_find(screen, "SetSlot2") as Button).get_global_rect().get_center()
	_drag(card, second)
	assert_eq(_names(screen), ["1: Empty", "2: Empty"])
	_drag(card, first)
	assert_eq(_names(screen), ["1: War Cry", "2: Empty"])
	assert_eq(_applied, [])
	assert_eq(screen.projection()["loadout"], [])


func test_promotion_guidance_and_weapon_are_separate_from_class_slots() -> void:
	var build := Fixtures.build("warrior", 30, 0)
	build["weapon_family"] = "hammer"
	var screen := await _open(build)
	assert_eq(_names(screen), ["1: Empty", "2: Empty"])
	assert_string_contains((_find(screen, "LoadoutHint") as Label).text, "Lv.31 for 1 SP")
	assert_eq((_find(screen, "WeaponActive") as Label).text, "Ground Slam")
	assert_not_null((_find(screen, "WeaponIcon") as TextureRect).texture)
	assert_eq(screen.find_children("LockedSlot", "Label", true, false).size(), 2)
	_press(screen, "EditLoadout")
	_press(screen, "Card_warrior_war_cry")
	assert_true((_find(screen, "SetSlot1") as Button).disabled)
	assert_eq(_applied, [])


func test_dpad_reaches_every_card_action_and_close() -> void:
	var screen := await _open(_warrior_50())
	var seen: Dictionary = {}
	var queue: Array = [_focused()]
	while not queue.is_empty():
		var here: Control = queue.pop_back()
		if seen.has(here):
			continue
		seen[here] = true
		for side: Side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
			queue.append(here.get_node(here.get_focus_neighbor(side)))
	for node: Node in screen.find_children("Card_*", "Button", true, false):
		assert_true(seen.has(node), String(node.name))
	for node_name: String in ["CloseSkillBuild", "Upgrade"]:
		assert_true(seen.has(_find(screen, node_name)), node_name)


func test_accept_jumps_to_actions_cancel_steps_back_then_closes() -> void:
	var screen := await _open(_warrior_50())
	var card := _find(screen, "Card_warrior_war_cry") as Button
	assert_eq(_focused(), card, "first card has focus on open")
	_action("ui_accept")
	await wait_frames(1)
	var upgrade := _find(screen, "Upgrade") as Button
	assert_eq(_focused(), upgrade)
	_action("ui_cancel")
	assert_eq(_focused(), card)
	_action("ui_right")
	assert_eq(screen.selected_skill(), &"warrior_rending_slash", "selection follows card focus")
	_action("ui_cancel")
	await wait_frames(3)
	assert_null(_view.get_node_or_null(Screen.LAYER_NAME))
	assert_eq(_focused(), _opener)


func test_focus_stays_on_screen_when_the_used_button_becomes_disabled() -> void:
	var screen := await _open(Fixtures.build("warrior", 31, 1))
	_action("ui_accept")
	await wait_frames(1)
	assert_eq(_focused(), _find(screen, "Upgrade"))
	screen.show_build(Fixtures.build("warrior", 31, 0, {"warrior_war_cry": 1}))
	await wait_frames(1)
	assert_eq(_focused(), _find(screen, "Card_warrior_war_cry"))


func test_a_second_open_returns_the_same_layer() -> void:
	await _open(Fixtures.build("warrior", 31, 1))
	var layer := Screen.open(_opener, Fixtures.build("warrior", 31, 1), Widgets.new())
	assert_eq(_view.get_children().filter(func(n: Node) -> bool: return n is CanvasLayer), [layer])


func _noticed(screen: Control) -> String:
	var label := _find(screen, "CommandNotice") as Label
	return "" if label == null else label.text


func test_a_refusal_notice_changes_nothing_else_and_lasts_until_another_revision() -> void:
	var screen := await _open(_warrior_50())
	_action("ui_accept")
	await wait_frames(1)
	var holder := _focused()
	var before: Dictionary = screen.projection().duplicate(true)
	var rect := (_find(screen, "Branches") as Control).get_global_rect()
	screen.show_notice("Skill points changed. Try again.")
	await wait_frames(1)
	assert_eq(_noticed(screen), "Skill points changed. Try again.")
	assert_true((_find(screen, "CommandNotice") as Label).is_visible_in_tree())
	assert_eq(_focused(), holder)
	assert_eq(screen.projection(), before)
	assert_eq((_find(screen, "Branches") as Control).get_global_rect(), rect)
	screen.show_notice("Your progress could not be saved, so the change was not applied. "
		+ "Free some disk space and try again.")
	await wait_frames(2)
	assert_eq((_find(screen, "Branches") as Control).get_global_rect(), rect, "two lines move nothing")
	assert_eq(_clipped(screen, SIZES[0]).filter(func(s: String) -> bool: return s.begins_with("outside")), [])
	screen.show_notice("Skill points changed. Try again.")
	screen.show_build(_warrior_50())
	assert_eq(_noticed(screen), "Skill points changed. Try again.", "same revision keeps it")
	var next := _warrior_50()
	next["revision"] = 5
	screen.show_build(next)
	assert_eq(_noticed(screen), "", "another revision clears it")
	screen.show_notice("Refused")
	screen.show_notice("")
	assert_eq(_noticed(screen), "")


func test_focus_taken_behind_the_overlay_comes_back() -> void:
	var screen := await _open(_warrior_50())
	_action("ui_accept")
	await wait_frames(1)
	var holder := _focused()
	var rebuilt := Button.new()
	_view.add_child(rebuilt)
	rebuilt.grab_focus()
	await wait_frames(2)
	assert_eq(_focused(), holder)
	assert_true(screen.is_ancestor_of(_focused()))


func test_a_higher_overlay_keeps_its_focus() -> void:
	await _open(_warrior_50())
	var above := CanvasLayer.new()
	above.layer = 50
	_view.add_child(above)
	var button := Button.new()
	above.add_child(button)
	button.grab_focus()
	await wait_frames(3)
	assert_eq(_focused(), button)


func test_closed_comes_after_the_layer_is_gone_and_respects_its_focus() -> void:
	var screen := await _open(_warrior_50())
	_opener.free()
	var replacement := Button.new()
	_view.add_child(replacement)
	var seen: Array = []
	screen.closed.connect(func() -> void:
		# Recorded as facts now: a freed object would compare equal to null later.
		seen.append(_view.find_child("SkillBuildScreen", true, false) == null)
		seen.append(_focused() == null)
		replacement.grab_focus())
	screen.close()
	await wait_frames(3)
	assert_eq(seen, [true, true], "no layer and no focus held when closed is emitted")
	assert_eq(_focused(), replacement)


func test_close_leaves_focus_to_whoever_already_holds_it() -> void:
	var screen := await _open(_warrior_50())
	var other := Button.new()
	_view.add_child(other)
	screen.closed.connect(other.grab_focus)
	screen.close()
	await wait_frames(3)
	assert_eq(_focused(), other)


func _clipped(screen: Control, size: Vector2i) -> Array:
	var bad: Array = []
	var bounds := Rect2(Vector2.ZERO, Vector2(size))
	for node: Node in screen.find_children("*", "Control", true, false):
		var control := node as Control
		if not control.is_visible_in_tree():
			continue
		var scroll := _find(screen, "DetailText") as ScrollContainer
		if scroll.is_ancestor_of(control):
			continue # Detail text has its own clipping and keyboard navigation.
		if not bounds.grow(0.5).encloses(control.get_global_rect()):
			bad.append("outside %s %s" % [control.get_path(), control.get_global_rect()])
		if control is Label:
			var label := control as Label
			if label.autowrap_mode == TextServer.AUTOWRAP_OFF:
				if label.size.x + 0.5 < label.get_minimum_size().x:
					bad.append("narrow %s '%s'" % [label.get_path(), label.text])
			elif label.get_visible_line_count() < label.get_line_count():
				bad.append("lines %s '%s'" % [label.get_path(), label.text])
		var parent := control.get_parent()
		if parent is VBoxContainer and parent.name == &"Lines":
			var card := parent.get_parent() as Control
			if not card.get_global_rect().grow(0.5).encloses(control.get_global_rect()):
				bad.append("card %s '%s'" % [card.name, (control as Label).text])
	return bad


## Builds made only of accepted real transactions, so each is one a player can reach.
func _walked(profession: String, level: int, steps: int, rng: RandomNumberGenerator) -> Dictionary:
	var row := {"rank_id": "rank_1", "class_id": profession, "level": level, "world_progress": {"areas": {}},
		"learned_skills": {}, "skill_points": SkillPointLedger.earned_for(level, &"rank_1", []),
		"skill_loadout": []}
	var ids := _ids(profession)
	for step: int in steps:
		var operation: StringName = [Transaction.LEARN, Transaction.RANK_UP, Transaction.RANK_UP,
			Transaction.SET_SLOT, Transaction.CLEAR_SLOT][rng.randi_range(0, 4)]
		var staged := Transaction.stage(row, operation,
			StringName("" if operation == Transaction.CLEAR_SLOT else ids[rng.randi_range(0, ids.size() - 1)]),
			rng.randi_range(0, 1))
		if staged.accepted:
			row = staged.row
	return _as_build(row)


func _as_build(row: Dictionary) -> Dictionary:
	var profession: String = row["class_id"]
	var available: Array = _ids(profession).filter(func(id: String) -> bool:
		return V101SkillCombatCatalog.has_definition(StringName(id)))
	return Fixtures.build(profession, row["level"], row["skill_points"], row["learned_skills"],
		row["skill_loadout"], available)


func _ids(profession: String) -> Array:
	return V101SkillCatalog.for_class(StringName(profession)).filter(
		func(node: SkillNodeDef) -> bool: return node.kind != SkillNodeDef.CORE).map(
		func(node: SkillNodeDef) -> String: return String(node.skill_id))


## Every profession: the fresh Lv.31 row, each single skill that 1 SP can buy, and seeded walks.
func _legal_builds() -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = 13
	var builds: Array = []
	for class_id: StringName in V101SkillCatalog.class_ids():
		var profession := String(class_id)
		var fresh := {"rank_id": "rank_1", "class_id": profession, "level": 31, "world_progress": {"areas": {}},
			"learned_skills": {}, "skill_points": 1, "skill_loadout": []}
		builds.append(_as_build(fresh))
		for id: String in _ids(profession):
			var staged := Transaction.stage(fresh, Transaction.LEARN, StringName(id))
			if staged.accepted:
				builds.append(_as_build(staged.row))
		var walks := 8 if profession == "warrior" else 1
		for walk: int in walks:
			builds.append(_walked(profession, 80 if walk % 2 == 0 else rng.randi_range(31, 79), 80, rng))
	return builds


func test_no_legal_build_overflows_or_clips_at_either_size() -> void:
	var builds := _legal_builds()
	var states := 0
	var failures: Array = []
	for size: Vector2i in SIZES:
		var screen := await _open(builds[0], size)
		var margin := _find(screen, "Margin") as Control
		for build: Dictionary in builds:
			screen.show_notice("")
			screen.show_build(build)
			for id: String in _ids(build["profession"]):
				screen.select(StringName(id))
				for notice: String in ["", LONG_NOTICE]:
					screen.show_notice(notice)
					await wait_process_frames(1)
					states += 1
					var bad := _clipped(screen, size)
					if margin.size.y > size.y + 0.5:
						bad.append("screen is %d px tall" % int(margin.size.y))
					if not bad.is_empty() and failures.size() < 5:
						failures.append("%s %s %s %s\n %s" % [size, id, build["learned"], notice.length(),
							"\n ".join(bad.slice(0, 3))])
	gut.p("fit sweep: %d states from %d builds" % [states, builds.size()])
	assert_gt(states, 800)
	assert_true(failures.is_empty(), "\n".join(failures))


func test_overlong_detail_text_scrolls_by_keyboard_instead_of_growing_the_screen() -> void:
	var screen := await _open(_warrior_50())
	var text := _find(screen, "DetailText") as ScrollContainer
	assert_true(text.is_visible_in_tree())
	# The last card, so the next Tab stop is the detail pane.
	var card := _find(screen, "Card_warrior_fault_line") as Button
	card.grab_focus()
	await wait_process_frames(2)
	var effect := _find(screen, "SkillEffect") as Label
	effect.text = "One more line of effect text.\n".repeat(40)
	effect.visible = true
	await wait_process_frames(3)
	assert_eq((_find(screen, "Margin") as Control).size.y, float(SIZES[0].y))
	assert_eq(_clipped(screen, SIZES[0]).filter(func(s: String) -> bool:
		return s.begins_with("outside") and not s.contains("DetailText")), [])
	assert_eq(text.focus_mode, Control.FOCUS_ALL)
	_action("ui_focus_next")
	assert_eq(_focused(), text, "in the Tab order")
	var bar := text.get_v_scroll_bar()
	for _step: int in 60:
		if bar.value + bar.page >= bar.max_value - 0.5:
			break
		_action("ui_down")
		assert_eq(_focused(), text)
	assert_almost_eq(bar.value + bar.page, bar.max_value, 0.5, "down reaches the end")
	_action("ui_down")
	assert_eq(_focused(), _find(screen, "EditLoadout"), "then moves on")
	_action("ui_up")
	assert_eq(_focused(), text)
	_action("ui_up")
	assert_lt(bar.value + bar.page, bar.max_value - 0.5, "up scrolls back")
	_action("ui_cancel")
	assert_eq(_focused(), card)


func _respec_build(gold: int = 5000) -> Dictionary:
	return Fixtures.build("warrior", 35, 2, {"warrior_war_cry": 2, "warrior_whirl": 1},
		["warrior_war_cry"], Fixtures.LIVE, gold)


func test_a_refund_needs_a_second_press_and_a_double_click_charges_nothing() -> void:
	var screen := await _open(_respec_build())
	_now = [1000]
	screen.set("clock_msec", func() -> int: return _now[0])
	var refund := _find(screen, "Respec") as Button
	assert_eq([refund.text, refund.disabled], ["Refund all · 1750 gold", false])
	_double_click(refund) # Both inside one frame: nothing is charged.
	await wait_frames(2)
	assert_eq(_commands, [])
	var cancel := _find(screen, "CancelRespec") as Button
	cancel.pressed.emit()
	await wait_frames(2)
	var at := refund.get_global_rect()
	_click(at.get_center())
	await wait_frames(2)
	assert_eq(cancel.get_global_rect(), at, "Cancel sits where Refund was")
	_click(at.get_center()) # The second click of a slower double click.
	await wait_frames(2)
	assert_eq([_commands, refund.visible], [[], true])
	refund.pressed.emit()
	var confirm := _find(screen, "ConfirmRespec") as Button
	assert_eq([refund.visible, confirm.visible, confirm.text], [false, true, "Refund for 1750 gold"])
	assert_eq((_find(screen, "RefundNote") as Label).text,
		"Refund 2 learned skills (3 SP) and empty both slots? Costs 1750 of your 5000 gold.")
	assert_eq(_focused(), _find(screen, "CancelRespec"))
	confirm.pressed.emit()
	assert_eq(_commands, [], "too soon")
	(_find(screen, "CancelRespec") as Button).pressed.emit()
	assert_eq([refund.visible, confirm.visible, _focused() == refund], [true, false, true])
	refund.pressed.emit()
	_action("ui_cancel")
	assert_eq([confirm.visible, _commands], [false, []], "Esc only leaves the question")
	assert_not_null(_view.get_node_or_null(Screen.LAYER_NAME))
	refund.pressed.emit()
	_now[0] += 400
	_action("ui_focus_prev")
	assert_eq(_focused(), confirm, "keyboard reaches both presses")
	_action("ui_accept")
	confirm.pressed.emit()
	assert_eq(_commands, [[&"respec", &"", -1]], "once")


func test_the_accepted_refund_is_shown_and_a_short_or_empty_build_cannot_refund() -> void:
	var screen := await _open(_respec_build())
	_now = [1000]
	screen.set("clock_msec", func() -> int: return _now[0])
	var after := Fixtures.build("warrior", 35, 5, {}, [], Fixtures.LIVE, 3250)
	after["revision"] = 5
	screen.skill_command.connect(func(_o: StringName, _i: StringName, _s: int) -> void: screen.show_build(after))
	(_find(screen, "Respec") as Button).pressed.emit()
	_now[0] += 400
	(_find(screen, "ConfirmRespec") as Button).pressed.emit()
	await wait_frames(2)
	var refund := _find(screen, "Respec") as Button
	assert_eq([refund.visible, refund.disabled], [true, true])
	assert_eq(refund.text, "Nothing to refund")
	assert_eq(((_find(screen, "PointsChip").get_child(0)) as Label).text, "Skill points: 5")
	assert_eq((_find(screen, "Loadout1") as Label).text, "1: Empty")
	assert_true(screen.is_ancestor_of(_focused()))
	var poor := _respec_build(1749)
	poor["revision"] = 6
	screen.show_build(poor)
	assert_true(refund.disabled)
	assert_eq([refund.text, refund.tooltip_text], ["Refund needs 1750 gold", "Needs 1750 gold, you have 1749"])
	refund.pressed.emit()
	assert_false((_find(screen, "ConfirmRespec") as Button).visible)


func test_the_open_question_fits_and_closes_when_the_build_changes() -> void:
	for size: Vector2i in SIZES:
		var screen := await _open(_respec_build(), size)
		(_find(screen, "Respec") as Button).pressed.emit()
		await wait_frames(2)
		assert_eq(_clipped(screen, size), [], str(size))
		var next := _respec_build()
		next["revision"] = 9
		screen.show_build(next)
		assert_false((_find(screen, "ConfirmRespec") as Button).visible)


func test_every_skill_has_a_distinct_cached_badge() -> void:
	var seen := {}
	for profession in V101SkillCatalog.class_ids():
		for skill in V101SkillCatalog.for_class(profession):
			var badge := Screen.Glyphs.texture(skill.skill_id)
			assert_not_null(badge, skill.skill_id)
			if badge == null:
				continue
			assert_same(badge, Screen.Glyphs.texture(skill.skill_id))
			var pixels := badge.get_image().get_data()
			assert_false(seen.has(pixels), skill.skill_id)
			seen[pixels] = true
	assert_eq(seen.size(), 65)
	assert_null(Screen.Glyphs.texture(&""))


func test_selected_card_detail_and_loadout_share_badges() -> void:
	var screen := await _open(_warrior_50())
	for i in SLOTTED.size():
		var id := StringName(SLOTTED[i])
		screen.select(id)
		var card := _find(screen, "Card_" + String(id)) as Button
		var icon := card.get_node("SkillIcon") as TextureRect
		assert_eq(icon.mouse_filter, Control.MOUSE_FILTER_IGNORE)
		assert_same(icon.texture, Screen.Glyphs.texture(id))
		assert_same(icon.texture, (_find(screen, "DetailIcon") as TextureRect).texture)
		assert_same(icon.texture, (_find(screen, "LoadoutIcon%d" % (i + 1)) as TextureRect).texture)
	assert_same((_find(screen, "CoreIcon") as TextureRect).texture, Screen.Glyphs.texture(&"warrior_iron_will"))


func test_diagram_and_next_rank_are_detached_and_upgrade_cue_requires_confirmation() -> void:
	var build := Fixtures.build("warrior", 31, 1)
	var screen := await _open(build)
	var icon := _find(screen, "Card_warrior_war_cry").get_node("SkillIcon") as TextureRect
	var diagram := _find(screen, "SkillDiagram") as Screen.Diagram
	var comparison := _find(screen, "NextRank") as Label
	# V101-D117: a self buff has no area to preview, and the next rank is said before learning.
	screen.select(&"warrior_war_cry")
	assert_false(diagram.visible)
	assert_true(comparison.visible)
	assert_eq(comparison.text, "Next rank: +12% attack speed for 8s")
	screen.select(&"warrior_rending_slash")
	assert_true(diagram.visible, "a cone has an area")
	var before: Dictionary = screen.projection().duplicate(true)
	diagram.replay()
	diagram.replay()
	assert_eq(_commands, [])
	assert_eq(screen.projection(), before)
	screen.select(&"warrior_war_cry")
	screen.show_build(build)
	assert_eq(icon.self_modulate, Color.WHITE)
	screen.show_build(Fixtures.build("warrior", 31, 0, {"warrior_war_cry": 1}))
	assert_true(comparison.visible)
	assert_eq(comparison.text, "Next rank: +14% attack speed for 8s")
	assert_gt(icon.self_modulate.r, 1.0)
	assert_eq(_commands, [])


func test_diagram_previews_capstone_without_mutating_authored_shape_and_respects_reduced_motion() -> void:
	var screen := await _open(Fixtures.build("warrior", 31, 1), SIZES[0], true)
	var diagram := _find(screen, "SkillDiagram") as Screen.Diagram
	var icon := _find(screen, "Card_warrior_war_cry").get_node("SkillIcon") as TextureRect
	screen.show_build(Fixtures.build("warrior", 31, 0, {"warrior_war_cry": 1}))
	assert_eq(icon.self_modulate, Color.WHITE)
	assert_eq(diagram.tooltip_text, "")
	var base := V101SkillCombatCatalog.definition(&"warrior_whirl")
	diagram.preview(&"warrior_maelstrom")
	assert_eq(diagram._shape.radius, V101SkillCombatCatalog.upgrade_for_skill(&"warrior_whirl").radius)
	assert_eq(diagram._progress, 1.0)
	diagram.preview(&"warrior_whirl")
	assert_eq(diagram._shape, base.shape)
	assert_eq(V101SkillCombatCatalog.definition(&"warrior_whirl"), base)


func test_live_skill_labels_translate_once_and_keep_their_source_across_locale_changes() -> void:
	var language := preload("res://game/presentation/ui/shared/vietnamese.gd")
	var previous := TranslationServer.get_locale()
	language.apply(1)
	var build := Fixtures.build("warrior", 31, 0, {"warrior_war_cry": 1}, ["warrior_war_cry"])
	build["weapon_family"] = "sword"
	var screen := await _open(build)
	var card := screen.find_child("Card_warrior_war_cry", true, false) as Button
	var card_name := card.get_node("Lines/Name") as Label
	var slot_name := _find(screen, "Loadout1") as Label
	var detail_name := _find(screen, "SkillName") as Label
	var weapon := _find(screen, "WeaponActive") as Label
	var weapon_caption := _find(screen, "WeaponCaption") as Label
	var heading := _find(screen, "LoadoutHeading") as Label
	var edit := _find(screen, "EditLoadout") as Button
	var slot := _find(screen, "SetSlot1") as Button
	var clear := _find(screen, "ClearSlot1") as Button
	var rank := card.get_node("Lines/Rank") as Label
	screen.select(&"warrior_war_cry")
	await wait_frames(2)
	# atr() is Godot's auto-translation path on the actual displayed Label or Button.
	# Do not use tr() on an already localized source: fragments such as Chi would be translated twice.
	assert_eq(card_name.atr(card_name.text), "Chiến hống")
	assert_eq(detail_name.atr(detail_name.text), "Chiến hống")
	assert_eq(slot_name.atr(slot_name.text), "1: Chiến hống")
	assert_eq(weapon.atr(weapon.text), "Chiêu chủ động của kiếm")
	assert_eq(weapon_caption.atr(weapon_caption.text), "Kỹ năng vũ khí · Kiếm")
	assert_eq(heading.atr(heading.text), "Bộ kỹ năng")
	# V101-D115: a skill rank is "Mức"; the slot is the numbered badge on the node.
	assert_eq(rank.atr(rank.text), "Mức 1/5")
	assert_eq(screen.marks_of(&"warrior_war_cry"), [&"equipped"])
	assert_eq(slot.accessibility_name, "Ô 1 · Chiến hống")
	assert_eq(clear.atr(clear.tooltip_text), "Gỡ chiêu ở ô 1. Nếu ô 2 có chiêu, chiêu đó sẽ chuyển lên ô 1.")
	assert_eq(edit.atr(edit.text), tr("Edit"))
	assert_eq(tr("Chi"), "Khí", "The legitimate Monk resource remains translated")
	language.apply(0)
	await wait_frames(2)
	assert_eq(card_name.atr(card_name.text), "War Cry")
	assert_eq(detail_name.atr(detail_name.text), "War Cry")
	assert_eq(slot_name.atr(slot_name.text), "1: War Cry")
	assert_eq(weapon.atr(weapon.text), "Sword active skill")
	assert_eq(weapon_caption.atr(weapon_caption.text), "Weapon skill · Sword")
	assert_eq(heading.atr(heading.text), "Skill Loadout")
	assert_eq(rank.atr(rank.text), "Rank 1/5")
	assert_eq(slot.accessibility_name, "Slot 1 · War Cry")
	assert_eq(clear.atr(clear.tooltip_text), "Clear Slot 1. If Slot 2 is filled, it moves up to Slot 1.")
	assert_eq(edit.atr(edit.text), "Edit")
	language.apply(1)
	await wait_frames(2)
	assert_eq(slot_name.atr(slot_name.text), "1: Chiến hống")
	assert_eq(weapon.atr(weapon.text), "Chiêu chủ động của kiếm")
	assert_eq(screen.projection()["loadout"], ["warrior_war_cry"])
	assert_eq(_applied, [])
	TranslationServer.set_locale(previous)


## A warrior at a higher rank, with the points its ledger would hold.
func _ranked_build(rank: StringName, level: int, loadout: Array) -> Dictionary:
	var spent := SkillPointLedger.spent_for(V101SkillCatalog.for_class(&"warrior"), LEARNED)
	var build := Fixtures.build("warrior", level,
		SkillPointLedger.earned_for(level, rank, []) - spent, LEARNED, loadout)
	build["rank_id"] = String(rank)
	return build


func test_rank_two_and_three_show_edit_and_apply_their_slots_in_order() -> void:
	var four: Array = ["warrior_rending_slash", "warrior_whirl", "warrior_war_cry", "warrior_earthsplitter"]
	for row: Array in [[&"rank_2", 81, 3], [&"rank_3", 151, 4]]:
		var count: int = row[2]
		for size: Vector2i in SIZES:
			_applied = []
			var screen := await _open(_ranked_build(row[0], row[1], []), size)
			assert_eq(_names(screen).filter(func(text: String) -> bool: return text.ends_with("Empty")).size(),
				_names(screen).size(), str(size))
			_press(screen, "EditLoadout")
			for index: int in count:
				_press(screen, "Card_%s" % four[index])
				_press(screen, "SetSlot%d" % (index + 1))
			await wait_frames(2)
			for index: int in 4:
				assert_eq((_find(screen, "SetSlot%d" % (index + 1)) as Button).is_visible_in_tree(), index < count,
					"%s slot %d" % [row[0], index + 1])
			assert_eq(screen.find_children("LockedSlot", "Label", true, false).filter(
				func(label: Label) -> bool: return label.is_visible_in_tree()).size(), 4 - count)
			assert_eq((_find(screen, "LoadoutHint") as Label).text,
				"Drag or select a learned active, then choose a slot.")
			assert_eq(_clipped(screen, size), [], "%s %s" % [row[0], size])
			assert_lt((_find(screen, "Margin") as Control).size.y, size.y + 0.5)
			_press(screen, "ApplyLoadout")
			assert_eq(_applied, [[four.slice(0, count), 4]], "slot order is cast order")
			screen.show_build(_ranked_build(row[0], row[1], four.slice(0, count)))
			screen.finish_loadout_apply(true)
			await wait_frames(2)
			assert_eq(screen.projection()["loadout"], four.slice(0, count))
			assert_eq(_clipped(screen, size), [], "%s %s saved" % [row[0], size])


func _card_line(screen: Control, id: String, line: String) -> Label:
	return _find(screen, "Card_" + id).get_node("Lines/" + line) as Label


func test_the_four_node_states_carry_different_marks() -> void:
	var learned := {"warrior_war_cry": 1, "warrior_rending_slash": 1}
	var screen := await _open(Fixtures.build("warrior", 36, 4, learned, ["warrior_rending_slash"]))
	assert_eq(screen.marks_of(&"warrior_earthsplitter"), [&"learnable"])
	assert_eq(screen.marks_of(&"warrior_war_cry"), [&"raise"], "learned, not slotted, can rank up")
	assert_eq(screen.marks_of(&"warrior_rending_slash"), [&"equipped", &"raise"])
	assert_eq(screen.marks_of(&"warrior_whirl"), [&"locked"])
	var dim := _find(screen, "Card_warrior_whirl").get_node("SkillIcon") as TextureRect
	assert_almost_eq(dim.modulate.a, 0.4, 0.001)
	assert_true((_find(screen, "Card_warrior_war_cry").get_node("Lines/Pips") as Control).visible)
	assert_false((_find(screen, "Card_warrior_earthsplitter").get_node("Lines/Pips") as Control).visible)
	assert_eq(_card_line(screen, "warrior_earthsplitter", "Status").text, "Learn: 1 SP")
	for size: Vector2i in SIZES:
		screen = await _open(Fixtures.build("warrior", 36, 4, learned), size)
		assert_gte((_find(screen, "Card_warrior_whirl").get_node("SkillIcon") as TextureRect).size.x, 72.0, str(size))


func test_one_row_label_gives_both_gates_and_cards_show_the_unmet_points_and_target() -> void:
	var live: Array = Fixtures.LIVE + ["warrior_maelstrom"]
	var screen := await _open(Fixtures.build("warrior", 40, 10, {}, [], live))
	var texts := func(tier: int) -> Array:
		var points := _find(screen, "GatePoints_%d" % tier) as Label
		return [(_find(screen, "GateLevel_%d" % tier) as Label).text,
			points.text if points.visible else "", (_find(screen, "GateLock_%d" % tier) as TextureRect).visible]
	assert_eq([texts.call(1), texts.call(2), texts.call(3), texts.call(4)], [
		["Lv.31", "", false], ["Lv.40", "3 points", false],
		["Lv.50", "6 points", true], ["Lv.60", "10 points", true]])
	assert_eq(_card_line(screen, "warrior_iron_skin", "Status").text, "0/3 points")
	assert_eq(_card_line(screen, "warrior_whirl", "Status").text, "0/6 points")
	assert_eq(_card_line(screen, "warrior_maelstrom", "Status").text, "0/10 points\nRequires Whirl")
	# All gates met: the level is on the row label only, so the card says nothing about it.
	screen.show_build(Fixtures.build("warrior", 40, 8, {"warrior_war_cry": 2}))
	assert_eq(_card_line(screen, "warrior_whirl", "Status").text, "2/6 points")
	assert_false(_card_line(screen, "warrior_war_cry", "Status").visible)
	screen.show_build(Fixtures.build("warrior", 31, 1))
	assert_eq(_card_line(screen, "warrior_war_cry", "Status").text, "Learn: 1 SP")
	screen.show_build(Fixtures.build("warrior", 31, 0, {"warrior_war_cry": 1}))
	assert_eq(_card_line(screen, "warrior_earthsplitter", "Status").text, "Needs 1 SP")


func _equips(screen: Control) -> Array:
	var out: Array = []
	for index: int in 4:
		var button := _find(screen, "EquipSlot%d" % (index + 1)) as Button
		if button.is_visible_in_tree():
			out.append([button.text, button.disabled, button.tooltip_text])
	return out


func test_a_learned_active_equips_in_one_press_through_apply() -> void:
	var learned := {"warrior_war_cry": 3, "warrior_rending_slash": 1, "warrior_iron_skin": 1,
		"warrior_earthsplitter": 1}
	var screen := await _open(Fixtures.build("warrior", 45, 8, learned))
	screen.select(&"warrior_war_cry")
	assert_eq(_equips(screen), [["Equip slot 1", false, ""], ["Equip slot 2", true, "Fill Slot 1 first"]])
	screen.select(&"warrior_iron_skin")
	assert_eq(_equips(screen), [], "passives have no slot")
	screen.select(&"warrior_whirl")
	assert_eq(_equips(screen), [], "not learned")
	screen.select(&"warrior_war_cry")
	_press(screen, "EquipSlot2")
	assert_eq(_applied, [], "the gap rule refuses slot 2 first")
	_press(screen, "EquipSlot1")
	_press(screen, "EquipSlot1")
	assert_eq(_applied, [[["warrior_war_cry"], 4]], "one request, with the shown revision")
	assert_eq(_commands, [])
	var saved := Fixtures.build("warrior", 45, 8, learned, ["warrior_war_cry"])
	saved["revision"] = 5
	screen.finish_loadout_apply(true)
	screen.show_build(saved)
	await wait_frames(2)
	assert_eq(_focused(), _find(screen, "Card_warrior_war_cry"), "focus returns to the node")
	assert_eq(_equips(screen), [["In slot 1", true, "Already in Slot 1"], ["Equip slot 2", true, "Already in Slot 1"]])
	assert_eq(screen.marks_of(&"warrior_war_cry"), [&"equipped", &"raise"])
	screen.select(&"warrior_rending_slash")
	assert_eq(_equips(screen), [["Equip slot 1", false, "Replaces War Cry"], ["Equip slot 2", false, ""]])
	_press(screen, "EquipSlot2")
	assert_eq(_applied[-1], [["warrior_war_cry", "warrior_rending_slash"], 5])
	screen.finish_loadout_apply(false)
	screen.show_notice(LONG_NOTICE)
	assert_eq(screen.projection()["loadout"], ["warrior_war_cry"], "a refusal keeps the saved slots")
	assert_false((_find(screen, "EquipSlot2") as Button).disabled, "and can be retried")
	var two := Fixtures.build("warrior", 45, 8, learned, ["warrior_war_cry", "warrior_rending_slash"])
	two["revision"] = 6
	screen.show_build(two)
	assert_eq(_equips(screen), [["Equip slot 1", false, "Swaps with War Cry"], ["In slot 2", true, "Already in Slot 2"]])
	_press(screen, "EquipSlot1")
	assert_eq(_applied[-1], [["warrior_rending_slash", "warrior_war_cry"], 6], "a swap")
	screen.finish_loadout_apply(true)
	_press(screen, "EditLoadout")
	assert_eq(_equips(screen), [], "the draft flow owns the slots while editing")


func test_the_equip_buttons_follow_the_rank_and_the_keyboard() -> void:
	var four: Array = ["warrior_rending_slash", "warrior_whirl", "warrior_war_cry"]
	for size: Vector2i in SIZES:
		var screen := await _open(_ranked_build(&"rank_3", 151, four), size)
		screen.select(&"warrior_earthsplitter")
		await wait_frames(2)
		assert_eq(_equips(screen).size(), 4, str(size))
		assert_eq(_clipped(screen, size), [], str(size))
		screen.select(&"warrior_war_cry")
		await wait_frames(2)
		assert_eq(_clipped(screen, size), [], str(size))
		screen.select(&"warrior_earthsplitter")
		var fourth := _find(screen, "EquipSlot4") as Button
		var third := _find(screen, "EquipSlot3") as Button
		assert_eq(fourth.get_node(fourth.get_focus_neighbor(SIDE_LEFT)), third)
		assert_eq(third.get_node(third.get_focus_neighbor(SIDE_RIGHT)), fourth)
		fourth.grab_focus()
		_action("ui_accept")
		assert_eq(_applied[-1], [four + ["warrior_earthsplitter"], 4])


func test_the_new_skill_words_are_vietnamese() -> void:
	var translation: Translation = preload("res://game/presentation/ui/shared/vietnamese.gd").new()
	for row: Array in [["Rank 2/5", "Mức 2/5"], ["Rank 0 of 5", "Mức 0 trên 5"],
			["Next rank: +14% attack speed for 8s", "Mức kế: +14% tốc độ đánh trong 8s"],
			["Max rank reached", "Đã đạt mức tối đa"], ["Rank up (1 SP)", "Tăng mức (1 điểm)"],
			["Equip slot 2", "Gắn ô 2"], ["In slot 1", "Ở ô 1"], ["3 points", "3 điểm"],
			["0/3 points", "0/3 điểm"], ["Requires Whirl", "Cần học Lốc kiếm"], ["Lv.40", "Cấp 40"],
			["0/10 points\nRequires Whirl", "0/10 điểm\nCần học Lốc kiếm"], ["Needs 1 SP", "Cần 1 điểm"],
			["Replaces War Cry", "Thay Chiến hống"],
			["all ranks", "mọi mức"], ["Move Speed (all ranks)", "tốc độ di chuyển ở mọi mức"], ["Can learn", "Học được"], ["Requires", "Yêu cầu"]]:
		assert_eq(String(translation.get_message(row[0])), row[1], row[0])
