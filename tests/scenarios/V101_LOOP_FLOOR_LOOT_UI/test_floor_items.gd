extends "res://tests/scenarios/V101_LOOP_FLOOR_LOOT_UI/floor_loot_rig.gd"
## Floor items in the arena: drawing order, clicking, crowding and the pick-up-all button.


func test_click_picks_up_exactly_the_item_under_the_pointer() -> void:
	await _open()
	await _start_run()
	await _drop([_row(7, Vector2(-200, -60)), _row(8, Vector2(120, 90), "gold"), _row(9, Vector2(260, -80), "silver")])
	var speed := _node("Speed_1") as Button
	speed.grab_focus()
	await _tap(_spot(8).get_center())
	assert_eq(_game.calls, [["pick", 8]])
	assert_eq(_view.gui_get_focus_owner(), speed, "A floor click leaves keyboard focus in combat.")
	assert_eq(_picker().focus_mode, Control.FOCUS_NONE)
	assert_eq(_status(), "Picked up Starter Wand.")
	assert_eq(String(_main.get("_new_pack_item")), "item_108")
	assert_eq(_layer().call("floor_ids"), [7, 9])
	# Bare floor sends nothing, and the HUD under the overlay still takes its clicks.
	await _tap(_spot(9).get_center() + Vector2(0, 200))
	assert_eq(_game.calls.size(), 1)
	await _click("Speed_4")
	assert_eq(_game.time_scale, 4)


func test_hover_names_the_item_and_clears_when_the_pointer_leaves() -> void:
	await _open()
	await _start_run()
	await _drop([_row(1, Vector2.ZERO, "silver")])
	await _move(_spot(1).get_center())
	assert_eq(_picker().call("hovered_id"), 1)
	assert_eq(_picker().call("hover_text"), "Starter Wand  ·  Silver")
	await _move(_spot(1).get_center() + Vector2(0, 200))
	assert_eq(_picker().call("hover_text"), "")
	assert_eq(_picker().call("hovered_id"), -1)


func test_items_lie_below_actors_and_telegraphs_in_quality_colours() -> void:
	await _open()
	await _start_run()
	await _drop([_row(1, Vector2.ZERO, "gold")])
	var arena: ArenaView = _main.get("_arena_view")
	var layer := _layer()
	assert_true(layer.show_behind_parent)
	assert_lt(layer.get_index(), arena.telegraph_layer().get_index(), "Warning shapes draw over items.")
	assert_lt(layer.get_index(), arena.enemy_layer().get_index())
	assert_eq(layer.z_index, 0)
	var icon: Control = layer.call("icon_of", 1)
	assert_eq(icon.call("plate_edge"), preload("res://game/presentation/ui/inventory/gear_icon.gd").QUALITY_TINTS["gold"])
	assert_not_null(icon.call("registered_icon_texture") if icon.get("entry").known else null,
		"The floor shows the registered item art.")
	# An unchanged list keeps the same nodes.
	var before := icon.get_instance_id()
	_game.publish()
	await _settle()
	assert_eq((layer.call("icon_of", 1) as Control).get_instance_id(), before)


func _crowd(size: Vector2i) -> void:
	await _open(size)
	await _start_run()
	var half := (_main.get("_arena_view") as ArenaView).arena.half_extents
	var rows: Array = []
	for index: int in 14:
		rows.append(_row(index, Vector2(30, 20) + Vector2(index % 3, index % 2)))
	for index: int in 6:
		rows.append(_row(14 + index, half * Vector2(1.0 if index % 2 == 0 else -1.0, 1.0 if index < 3 else -1.0)))
	await _drop(rows)
	var zone: Rect2 = (_main.get("_content") as Control).get_global_rect()
	for index: int in 20:
		var area := _spot(index)
		assert_true(area.size.x >= 44.0 and area.size.y >= 44.0, "item %d hit area %s" % [index, area.size])
		assert_true(zone.encloses(area.grow(-0.5)), "item %d stays in the arena area" % index)
		for other: int in range(index + 1, 20):
			assert_false(area.grow(-0.5).intersects(_spot(other)), "items %d and %d are separate" % [index, other])
		assert_eq(_picker().call("item_under", area.get_center()), index)
	# Removing the oldest leaves the others where the player saw them.
	var held := _spot(5)
	await _tap(_spot(0).get_center())
	assert_eq(_spot(5), held)
	await _tap(held.get_center())
	assert_eq(_game.calls, [["pick", 0], ["pick", 5]])


func test_twenty_crowded_items_stay_individually_clickable_at_1080() -> void:
	await _crowd(Vector2i(1920, 1080))


func test_twenty_crowded_items_stay_individually_clickable_at_720() -> void:
	await _crowd(Vector2i(1280, 720))


func test_a_zoomed_out_camera_keeps_the_hit_area() -> void:
	await _open()
	await _start_run()
	await _drop([_row(1, Vector2.ZERO), _row(2, Vector2.ZERO)])
	for view_scale: float in [0.8, 0.55, 0.4]:
		_layer().call("set_view_scale", view_scale)
		var area: Rect2 = _layer().call("hit_rect", 1)
		assert_true(area.size.x * view_scale >= 44.0, "scale %s" % view_scale)
		assert_false(area.grow(-0.5).intersects(_layer().call("hit_rect", 2)))


func _button_clear_of_the_hud(size: Vector2i) -> void:
	await _open(size)
	await _start_run()
	var button := _node("PickUpAll") as Button
	assert_false(button.is_visible_in_tree(), "Nothing on the floor.")
	var bar := _node("RunControls").get_global_rect()
	await _drop([_row(1, Vector2.ZERO), _row(2, Vector2(90, 0)), _row(3, Vector2(-90, 0))])
	assert_true(button.is_visible_in_tree())
	assert_eq(button.text, "PICK UP ALL (3)")
	assert_eq(button.focus_mode, Control.FOCUS_NONE)
	assert_eq(_node("RunControls").get_global_rect(), bar, "Showing it moves nothing.")
	var area := button.get_global_rect()
	assert_true(_main.get_viewport_rect().encloses(area))
	assert_true(area.size.y >= 44.0)
	assert_false(area.intersects((_main.get("_content") as Control).get_global_rect()), "outside the fight area")
	for node_name: String in ["HudStatusRow", "RunControls"]:
		assert_false(area.intersects(_node(node_name).get_global_rect()), node_name)
	assert_false(area.intersects((_main.get("_status_toast") as Control).get_global_rect()), "toast slot")
	var cluster: Dictionary = _main.get("_skill_controls")
	if cluster.has("active"):
		assert_false(area.intersects((cluster["active"] as Control).get_global_rect()), "skill bar")


func test_pick_up_all_is_outside_the_fight_and_the_hud_at_1080() -> void:
	await _button_clear_of_the_hud(Vector2i(1920, 1080))


func test_pick_up_all_is_outside_the_fight_and_the_hud_at_720() -> void:
	await _button_clear_of_the_hud(Vector2i(1280, 720))


func test_pick_up_all_shows_only_in_a_run_with_items_and_keeps_focus() -> void:
	await _open()
	await _start_run()
	await _drop([_row(1, Vector2.ZERO), _row(2, Vector2(90, 0)), _row(3, Vector2(-90, 0))])
	var speed := _node("Speed_2") as Button
	speed.grab_focus()
	await _click("PickUpAll")
	assert_eq(_game.calls, [["all"]])
	assert_eq(_view.gui_get_focus_owner(), speed)
	assert_eq((_node("PickUpAll") as Button).text, "PICK UP ALL (1)")
	assert_eq(_status(), "Picked up 2. Pack full: 1 still on the floor.")
	assert_true(_game.set_paused(true).accepted)
	await _settle()
	assert_true(_node("PickUpAll").is_visible_in_tree(), "PAUSED")
	await _click("CombatInventory")
	assert_false(_node("PickUpAll").is_visible_in_tree(), "Hidden behind the open Pack.")
	await _click("PackClose")
	assert_true(_node("PickUpAll").is_visible_in_tree())
	_game.forced_state = "FAILED"
	_game.publish()
	await _settle()
	assert_false(_node("PickUpAll").is_visible_in_tree(), "FAILED")
	assert_eq(_picker().call("item_under", _spot(3).get_center()), -1)
	_game.forced_state = ""
	assert_true(_game.return_to_menu().accepted)
	await _settle()
	assert_null(_node("PickUpAll"))
	assert_eq(_layer().call("count"), 0)


func test_refused_pickups_say_why_and_keep_the_item() -> void:
	await _open()
	await _start_run()
	await _drop([_row(1, Vector2.ZERO)])
	var said := {&"pack_full": "Pack full. Salvage an item to make room.",
		&"floor_item_gone": "That item is gone.", &"invalid_state": "Cannot pick up right now."}
	for reason: StringName in said:
		_game.reject_reason = reason
		await _tap(_spot(1).get_center())
		assert_eq(_status(), said[reason])
		await _click("PickUpAll")
		assert_eq(_status(), said[reason])
	assert_eq(_layer().call("count"), 1)
