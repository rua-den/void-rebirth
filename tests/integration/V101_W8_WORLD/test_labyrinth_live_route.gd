extends "res://tests/scenarios/V101_LOOP_AREA_LIVE/live_area_rig.gd"

const RUST: StringName = &"area_06"
const ABBEY: StringName = &"area_05"

var _mount_ui: bool = false
var _views: Dictionary = {}


## The same product scene in a real stretched SubViewport for pointer/scroll evidence.
## The other world test retains the original live rig and deterministic manual stepping.
func _open(catalog: WorldCatalog = null) -> MvpGame:
	if not _mount_ui:
		return super._open(catalog)
	var view := SubViewport.new()
	view.size = Vector2i(1280, 720)
	view.size_2d_override = Vector2i(1920, 1080)
	view.size_2d_override_stretch = true
	add_child(view)
	var main := MAIN.instantiate() as Control
	main.set_script(RouteMain)
	view.add_child(main)
	var game: MvpGame = main.get("_game")
	assert_not_null(game)
	main.set_process(false)
	game.clock().set_process(false)
	_games.append(game)
	_mains[game] = main
	_views[game] = view
	game.event_published.connect(func(event: Dictionary): _events.append(event))
	return game


func _close(game: MvpGame) -> void:
	var view := _views.get(game) as SubViewport
	super._close(game)
	_views.erase(game)
	if is_instance_valid(view):
		view.free()


func after_each() -> void:
	super.after_each()
	_mount_ui = false


func _settle_ui() -> void:
	await get_tree().process_frame
	await get_tree().process_frame


func _challenge_buttons(game: MvpGame) -> Array[Button]:
	var buttons: Array[Button] = []
	for node: Node in (_mains[game] as Control).find_children("ChallengeBoss", "Button", true, false):
		var button := node as Button
		# mvp_main retires the whole composition by queue_free; ignore children of that
		# retiring layout even before the next process frame actually frees them.
		var ancestor: Node = button
		var retiring := false
		while ancestor != null and ancestor != _mains[game]:
			if ancestor.is_queued_for_deletion():
				retiring = true
				break
			ancestor = ancestor.get_parent()
		if not retiring and button.is_visible_in_tree():
			buttons.append(button)
	return buttons


func _selected_challenge(game: MvpGame, area: StringName) -> Button:
	var buttons := _challenge_buttons(game)
	assert_eq(buttons.size(), 1, "only the selected cleared area's challenge is offered")
	if buttons.size() != 1:
		return null
	assert_eq(buttons[0].get_meta("area_id"), area)
	assert_false(buttons[0].disabled)
	return buttons[0]


func _scroll_to_challenge(game: MvpGame, button: Button) -> bool:
	var scroll := (_mains[game] as Control).find_child("WorldScroll", true, false) as ScrollContainer
	assert_not_null(scroll)
	if scroll == null:
		return false
	assert_true(scroll.follow_focus, "keyboard can follow the selected area's action")
	assert_true(scroll.is_ancestor_of(button))
	scroll.ensure_control_visible(button)
	await _settle_ui()
	var view: SubViewport = _views[game]
	var rect := button.get_global_rect()
	var onscreen := scroll.get_global_rect().grow(1.0).encloses(rect) \
		and Rect2(Vector2.ZERO, Vector2(view.size)).has_point(view.get_stretch_transform() * rect.get_center())
	assert_true(onscreen, "Challenge Boss must scroll fully into view at %s" % str(view.size))
	return onscreen


func _click_challenge(game: MvpGame, button: Button) -> bool:
	if not await _scroll_to_challenge(game, button):
		return false
	var view: SubViewport = _views[game]
	var center := button.get_global_rect().get_center()
	var hover := InputEventMouseMotion.new()
	hover.position = center
	hover.global_position = center
	view.push_input(hover, true)
	await _settle_ui()
	for down: bool in [true, false]:
		var pointer := InputEventMouseButton.new()
		pointer.position = center
		pointer.global_position = center
		pointer.button_index = MOUSE_BUTTON_LEFT
		pointer.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
		pointer.pressed = down
		view.push_input(pointer, true)
		await _settle_ui()
	return true


## Seeds a legal Rank I profile at the prior boss boundary; combat and all subsequent
## progress pass through the actual product scene and its durable reward route.
static func _rank_one(row: Dictionary, level: int, abbess_cleared: bool) -> void:
	_both_cleared(row)
	var world: Dictionary = row["world_progress"]
	world["area_unlocks"].append_array(["area_03", "area_04", "area_05"])
	world["areas"]["area_03"] = {"next_wave": 21, "cleared": true, "boss_clears": 1}
	world["areas"]["area_04"] = {"next_wave": 21, "cleared": true, "boss_clears": 1}
	world["areas"]["area_05"] = {"next_wave": 21, "cleared": abbess_cleared, "boss_clears": 1 if abbess_cleared else 0}
	if abbess_cleared and level >= 50:
		world["area_unlocks"].append("area_06")
	row["class_id"] = "warrior"
	row["rank_id"] = "rank_1"
	row["level"] = level
	var points := AttributeAllocation.earned_for(level, AttributeAllocation.RANK_1)
	row["earned_attribute_points"] = points
	row["unspent_attribute_points"] = points
	row["skill_points"] = level - 30 + 1 + (1 if abbess_cleared else 0)

func _seed_frontier(game: MvpGame, wave: int) -> MvpGame:
	var candidate := game._v101.snapshot()
	var selected := String(game._v101.selected_id())
	candidate["characters"][selected]["world_progress"]["areas"]["area_06"]["next_wave"] = wave
	var saved := game.profile_store.save_snapshot(SaveSnapshot.create(candidate))
	assert_true(saved.succeeded(), saved.diagnostics.summary())
	_close(game)
	return _open()


func test_abbess_clear_unlocks_rust_and_retry_reopen_preserves_earlier_world() -> void:
	if not _guard():
		return
	var game := _fresh(null, 30, _rank_one.bind(50, false))
	assert_false(game.loop.gate_open(RUST))
	assert_eq(_card(game, "area_06").get("lock_reason"), "Defeat Abbess of Tides")
	assert_false(game.select_area(RUST).accepted)
	assert_eq(_card(game, "area_07").get("lock_reason"), "Defeat Gearwright  ·  Reach Lv.60")
	assert_true(game.select_area(ABBEY).accepted)
	assert_eq(_challenge_buttons(game).size(), 0, "uncleared selected Abbey cannot challenge; locked Rust and unselected cleared areas cannot offer it")
	_start(game)
	assert_eq(game.director.run.wave, 21)
	assert_true(_win_until(game, func() -> bool: return _cleared(game, "area_05")))
	assert_true(game.return_to_menu().accepted)
	assert_true(_card(game, "area_06").get("selectable", false))
	assert_has(_stored(game)["world_progress"]["area_unlocks"], "area_06")
	var before := _area(game, "area_05")
	assert_true(game.select_area(RUST).accepted)
	_start(game)
	assert_eq([game.director.run.area_id, game.director.run.wave, game.director.run.farm], [RUST, 1, false])
	assert_true(_win_until(game, func() -> bool: return int(game._v101.loop_world()["areas"]["area_06"]["next_wave"]) == 2))
	assert_true(_win_until(game, func() -> bool: return game.director.run.wave == 2))
	_die(game)
	var attempt := game.director.run.attempt_id
	assert_true(game.retry().accepted)
	assert_gt(game.director.run.attempt_id, attempt)
	assert_eq([game.director.run.area_id, game.director.run.wave], [RUST, 2])
	assert_true(game.return_to_menu().accepted)
	_close(game)
	game = _open()
	assert_eq(game.selected_area_id, RUST)
	assert_eq(_area(game, "area_06")["next_wave"], 2)
	assert_eq(_area(game, "area_05"), before)
	assert_true(game.select_area(ABBEY).accepted)
	_start(game)
	assert_eq([game.director.run.area_id, game.director.run.wave, game.director.run.farm], [ABBEY, 15, true])


func test_rust_miniboss_once_final_boss_only_clears_and_farm_excludes_miniboss() -> void:
	if not _guard():
		return
	_mount_ui = true
	var game := _fresh(null, 30, _rank_one.bind(50, true))
	game = _seed_frontier(game, 10)
	assert_true(game.select_area(RUST).accepted)
	await _settle_ui()
	assert_eq(_challenge_buttons(game).size(), 0, "unselected cleared worlds do not show Challenge Boss")
	_start(game)
	var spawns: Dictionary = {}
	for _tick: int in 3000:
		for actor: CombatantSnapshot in game.snapshot().actors:
			if actor.team == Combatant.Team.ENEMY and actor.actor.definition_id == &"iron_bailiff":
				spawns[actor.actor.actor.actor_id] = true
		if int(game._v101.loop_world()["areas"]["area_06"]["next_wave"]) == 11:
			break
		_kill_enemies(game)
		game.step()
	assert_eq(spawns.size(), 1)
	assert_eq(AreaCatalog.shared().find(RUST).item_tier_at_wave(9), 2)
	assert_eq(AreaCatalog.shared().find(RUST).item_tier_at_wave(10), 3)
	assert_eq(_area(game, "area_06"), {"next_wave": 11, "cleared": false, "boss_clears": 0})
	assert_true(game.return_to_menu().accepted)
	await _settle_ui()
	assert_eq(_challenge_buttons(game).size(), 0, "Iron Bailiff is not the area's first clear")
	assert_false(game.start_boss_rematch(game._v101.revision()).accepted)
	game = _seed_frontier(game, 21)
	assert_true(game.select_area(RUST).accepted)
	_start(game)
	assert_eq([game.director.run.wave, game.director.run.is_boss_wave()], [21, true])
	assert_true(_win_until(game, func() -> bool: return _cleared(game, "area_06")))
	assert_eq(_area(game, "area_06"), {"next_wave": 21, "cleared": true, "boss_clears": 1})
	assert_does_not_have(_stored(game)["world_progress"]["area_unlocks"], "area_07")
	assert_true(game.return_to_menu().accepted)
	# Challenge access follows the selected cleared card, not a random bounty.
	for previous: StringName in [&"area_04", ABBEY, RUST]:
		assert_true(game.select_area(previous).accepted)
		await _settle_ui()
		assert_not_null(_selected_challenge(game, previous))
	_close(game)
	game = _open()
	assert_eq(game.selected_area_id, RUST, "cold menu retains the cleared Rust selection")
	await _settle_ui()
	var view: SubViewport = _views[game]
	for pixels: Vector2i in [Vector2i(1280, 720), Vector2i(1920, 1080)]:
		view.size = pixels
		await _settle_ui()
		var visible_button := _selected_challenge(game, RUST)
		if visible_button == null or not await _scroll_to_challenge(game, visible_button):
			return
		var card := (_mains[game] as Control).find_child("Area_area_06", true, false) as Button
		assert_not_null(card)
		var ink := card.find_child("TargetDropInk", true, false) as ColorRect
		var title := card.find_child("AreaTitle", true, false) as Label
		var facts := card.find_child("AreaFacts", false, false) as Label
		var drops := card.find_child("TargetDrop", false, false) as Label
		assert_string_contains(facts.text, "EQUIP TIER III AT RANK I LV.55")
		assert_eq(facts.get_visible_line_count(), 2, "both lines of facts fit at %s" % pixels)
		assert_true(card.get_global_rect().encloses(facts.get_global_rect()))
		assert_string_contains(drops.text, "T2  ·")
		assert_string_contains(drops.text, "T3  ·")
		assert_true(drops.text.ends_with("(W10+)"))
		assert_not_null(ink)
		assert_not_null(title)
		if ink != null and title != null:
			assert_true(ink.show_behind_parent and ink.mouse_filter == Control.MOUSE_FILTER_IGNORE)
			assert_lt(ink.get_global_rect().end.y, title.get_global_rect().position.y, "caption backing stays above title")
	view.size = Vector2i(1280, 720)
	await _settle_ui()
	var challenge := _selected_challenge(game, RUST)
	var previous_attempt := game.director.run.attempt_id
	var gold_before := _wallet(game).x
	if challenge == null or not await _click_challenge(game, challenge):
		return
	assert_eq([game.director.run.area_id, game.director.run.wave, game.director.run.farm], [RUST, 21, false])
	assert_eq(game.get_read_model()["loop"]["mode"], "BOSS_REMATCH")
	assert_gt(game.director.run.attempt_id, previous_attempt)
	assert_true(_win_until(game, func() -> bool: return int(game._v101.loop_world()["areas"]["area_06"]["boss_clears"]) == 2))
	assert_lt(_wallet(game).x - gold_before, 3000, "normal rematch loot, not another first-clear bonus")
	var marks: Array = _stored(game)["collection"]["milestones"]
	assert_eq(marks.count("ms.area_clear.area_06"), 1)
	assert_eq(marks.count("ms.first_clear_item.area_06"), 1)
	assert_true(game.return_to_menu().accepted)
	_start(game)
	assert_eq([game.director.run.area_id, game.director.run.wave, game.director.run.farm], [RUST, 15, true])
	assert_does_not_have(AreaCatalog.shared().farm_counts(RUST).keys(), &"iron_bailiff")
	assert_has(AreaCatalog.shared().farm_counts(RUST).keys(), &"turret")
	assert_eq(AreaCatalog.shared().find(RUST).item_tier_at_wave(15), 3)
