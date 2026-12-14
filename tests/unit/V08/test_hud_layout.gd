extends GutTest
## V08 through the real composition root (isolated store): combat centre and spawn edges stay clear,
## and a simulation tick updates the HUD without rebuilding it.

const MAIN: Script = preload("res://game/presentation/mvp/mvp_main.gd")

var _dirs: Array[String] = []


func after_each() -> void:
	for dir: String in _dirs:
		for file: String in DirAccess.get_files_at(dir):
			DirAccess.remove_absolute(dir + "/" + file)
		DirAccess.remove_absolute(dir)
	_dirs.clear()
	get_tree().auto_accept_quit = true


func _running_main() -> Control:
	var dir := "user://v08_test_%d" % Time.get_ticks_usec()
	_dirs.append(dir)
	var main := MAIN.new() as Control
	main.set("profile_store", ProfileSaveStore.create(dir))
	main.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child_autofree(main)
	await wait_process_frames(3)
	var game: MvpGame = main.get("_game")
	assert_true(game.start_run().accepted)
	await wait_process_frames(4)
	return main


func _arena_rect(main: Control) -> Rect2:
	var arena := main.get("_arena_view") as Node2D
	var definition: ArenaDefinition = (main.get("_game") as MvpGame).arena()
	var extent: Vector2 = definition.half_extents * 2.0 * arena.scale
	return Rect2(arena.position - extent * 0.5, extent)


func test_arena_edges_and_centre_are_never_covered_by_hud_plates() -> void:
	var main: Control = await _running_main()
	assert_eq(String((main.get("_last_model") as Dictionary).get("app_state", "")), "RUNNING")
	var arena: Rect2 = _arena_rect(main)
	assert_gt(arena.size.x, 400.0)
	var zone: Rect2 = (main.get("_content") as Control).get_global_rect()
	assert_true(zone.grow(1.0).encloses(arena), "arena %s fits the free zone %s" % [arena, zone])
	var covered: Array[String] = []
	for holder: Control in [main.get("_top_hud"), main.get("_footer")]:
		for plate: Control in holder.get_children():
			if plate.visible and plate.get_global_rect().grow(16.0).intersects(arena):
				covered.append(String(plate.name))
	assert_eq(covered, [], "no HUD plate or bar overlaps the arena, spawn edges included")
	assert_lte((main.get("_arena_view") as Node2D).scale.x, 1.0, "actors are never enlarged past their approved proportions")


func test_open_pack_keeps_the_arena_centre_clear() -> void:
	var main: Control = await _running_main()
	assert_null(main.find_child("PackAndEquipment", true, false), "closed pack is not instantiated")
	main.call("_toggle_inventory")
	await wait_process_frames(2)
	var panel := main.find_child("PackAndEquipment", true, false) as Control
	assert_not_null(panel)
	assert_true(panel.visible)
	var centre: Vector2 = _arena_rect(main).get_center()
	assert_false(panel.get_global_rect().has_point(centre), "the pack opens at the edge, not over the fight")
	main.call("_toggle_inventory")
	assert_false(panel.visible)
	await wait_process_frames(2)
	assert_null(main.find_child("PackAndEquipment", true, false), "closed pack is freed")


func test_a_simulation_tick_updates_the_hud_without_rebuilding_it() -> void:
	var main: Control = await _running_main()
	var controls: Dictionary = (main.get("_hud_controls") as Dictionary).duplicate()
	var bar: ProgressBar = controls["player_hp_bar"]
	var signature: String = String(main.get("_layout_signature"))
	var game: MvpGame = main.get("_game")
	var focus_target := main.find_child("CombatInventory", true, false) as Button
	focus_target.grab_focus()
	for step: int in range(30):
		game.step()
		main.call("_refresh", game.get_read_model())
	assert_same((main.get("_hud_controls") as Dictionary)["player_hp_bar"], bar, "same node after 30 ticks")
	assert_eq(String(main.get("_layout_signature")), signature, "no rebuild was triggered")
	assert_true(focus_target.has_focus(), "focus survived the ticks")
	var model: Dictionary = game.get_read_model()
	assert_eq((controls["player_hp_label"] as Label).text, "%d / %d HP" % [int(model["player"]["hp"]), int(model["player"]["max_hp"])], "label matches the facade sample")
	assert_eq((controls["wave_label"] as Label).text, "CONQUEST  ·  WAVE %02d / %02d" % [int(model["wave"]), int(model["wave_total"])])
	game.stop_run()


func test_boss_wave_reserves_top_visual_envelope_before_reveal() -> void:
	var main: Control = await _running_main()
	var portrait := main.find_child("HudPortrait", true, false) as ClassPreview
	assert_not_null(portrait, "normal and defeated HUD use the still-preview path")
	if portrait != null:
		assert_true(portrait.still)
	var original: Dictionary = (main.get("_last_model") as Dictionary).duplicate(true)
	var model: Dictionary = original.duplicate(true)
	model["wave"] = model.get("wave_total", 30)
	model["boss"] = {"present": false}
	main.call("_refresh", model)
	main.call("_fit_arena")
	var view := main.get("_arena_view") as Node2D
	var zone: Rect2 = (main.get("_content") as Control).get_global_rect()
	var ground := _arena_rect(main)
	var silhouette := ground.grow_individual(180.0 * view.scale.x, 350.0 * view.scale.y, 180.0 * view.scale.x, 40.0 * view.scale.y)
	assert_true(zone.grow(1.0).encloses(silhouette), "boss visual envelope fits above the spawn feet without HUD overlap")
	assert_lte(view.scale.x, 1.0)
	var reveal_position := view.position
	var reveal_scale := view.scale
	model["boss"] = {"present": true, "hp": 300, "max_hp": 600, "enraged": true}
	main.call("_refresh", model)
	main.call("_fit_arena")
	assert_eq(view.position, reveal_position, "no second jump at boss reveal")
	assert_eq(view.scale, reveal_scale)
	model["run_mode"] = "FARM"
	model["wave"] = int(model.get("wave_total", 30)) + 1
	model["boss"] = {"present": false}
	main.call("_refresh", model)
	main.call("_fit_arena")
	assert_false(bool(main.get("_boss_safe_fit")), "boss-free farm does not inherit the conquest margin")
	main.call("_refresh", original)
	main.call("_fit_arena")
	assert_false(bool(main.get("_boss_safe_fit")), "ordinary wave restores ordinary fit")
	assert_true(zone.grow(1.0).encloses(_arena_rect(main)))
	(main.get("_game") as MvpGame).stop_run()
