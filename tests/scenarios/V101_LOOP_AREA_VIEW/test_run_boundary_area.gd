extends "res://tests/integration/V101_LOOP_DIRECTOR/loop_rig.gd"
## The real MvpMain path dresses the arena from the model at the run boundary, without events.

const MAIN := preload("res://game/presentation/mvp/mvp_main.tscn")


class RouteMain extends "res://game/presentation/mvp/mvp_main.gd":
	func _launch_user_args() -> PackedStringArray:
		return PackedStringArray()

	func _launch_engine_args() -> PackedStringArray:
		return PackedStringArray()


func test_area_is_set_at_the_run_boundary_and_returns_to_area_01() -> void:
	if not _guard():
		return
	var main: Control = MAIN.instantiate() as Control
	main.set_script(RouteMain)
	add_child_autofree(main)
	var game: MvpGame = main.get("_game")
	main.set_process(false)
	game.clock().set_process(false)
	await wait_process_frames(2)
	var view: ArenaView = main.get("_arena_view")
	var art: ArenaEnvironment
	for child: Node in view.get_children():
		if child is ArenaEnvironment:
			art = child
	var menu: Dictionary = game.get_read_model().duplicate(true)
	var stock := art.layout_signature()
	var run := 0
	for area: String in ["area_02", "area_01", "area_03", "area_01"]:
		run += 1
		var model := menu.duplicate(true)
		model.merge({"app_state": "RUNNING", "area_id": area, "generation": run, "attempt_id": run}, true)
		var before := art.build_count()
		main.call("_on_state_changed", model)
		# Before any frame is drawn and with no combat event.
		assert_eq(art.area_id(), StringName(area))
		assert_eq(art.layout_signature() == stock, area == "area_01", area)
		await wait_process_frames(2)
		main.call("_on_state_changed", model.duplicate(true))
		await wait_process_frames(1)
		assert_eq(art.build_count() - before, 1, "one build for the %s run" % area)
		var back := menu.duplicate(true)
		back.merge({"area_id": area}, true)
		main.call("_on_state_changed", back)
		assert_eq(art.build_count() - before, 1, "leaving the run does not rebuild")
