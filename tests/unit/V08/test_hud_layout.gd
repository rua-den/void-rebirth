extends GutTest
## V08 through the real composition root (isolated store): combat centre and spawn edges stay clear,
## and a simulation tick updates the HUD without rebuilding it.

const StockFixture = preload("res://tests/support/v101_mvp_scene_fixture.gd")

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
	var store := ProfileSaveStore.create(dir)
	var safe := StockFixture._isolated_store(store) and not DirAccess.dir_exists_absolute(dir)
	assert_true(safe, "Refuse writes outside a fresh disposable bootstrap fixture.")
	if not safe:
		return null
	var main := StockFixture.new()
	var injected := main.inject_fixture(store, null)
	assert_true(injected, "Bind the same stock scene and store through the test-only adapter.")
	if not injected:
		main.free()
		return null
	_dirs.append(dir)
	main.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child_autofree(main)
	await wait_process_frames(3)
	var game: MvpGame = main.get("_game")
	assert_not_null(game)
	if game == null:
		return null
	var accepted: bool = game.start_run().accepted
	assert_true(accepted)
	if not accepted:
		return null
	await wait_process_frames(4)
	return main


func _arena_rect(main: Control) -> Rect2:
	var arena := main.get("_arena_view") as Node2D
	var definition: ArenaDefinition = (main.get("_game") as MvpGame).arena()
	var extent: Vector2 = definition.half_extents * 2.0 * arena.scale
	return Rect2(arena.position - extent * 0.5, extent)


func test_arena_edges_and_centre_are_never_covered_by_hud_plates() -> void:
	var main: Control = await _running_main()
	if main == null:
		return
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
	if main == null:
		return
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
	if main == null:
		return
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
	assert_eq((controls["player_hp_label"] as Label).text, "%d / %d" % [int(model["player"]["hp"]), int(model["player"]["max_hp"])], "label matches the facade sample")
	assert_eq((controls["wave_label"] as Label).text, "WAVE %02d / %02d" % [int(model["wave"]), int(model["wave_total"])])
	game.stop_run()


## The envelope change now eases in over ~0.7 s instead of snapping (ArenaCameraFit); the oracle
## below measures the settled fit, so finish the tween in 100 ms frames first.
func _fit_and_settle(main: Control) -> void:
	main.call("_fit_arena")
	for i in 12:
		main.call("_advance_arena_camera", 0.1)


func test_conquest_reserves_top_visual_envelope_from_start_through_reveal() -> void:
	var main: Control = await _running_main()
	if main == null:
		return
	var portrait := main.find_child("HudPortrait", true, false) as ClassPreview
	assert_not_null(portrait, "normal and defeated HUD use the still-preview path")
	if portrait != null:
		assert_true(portrait.still)
	var original: Dictionary = (main.get("_last_model") as Dictionary).duplicate(true)
	_fit_and_settle(main)
	var view := main.get("_arena_view") as Node2D
	var start_position := view.position
	var start_scale := view.scale
	var model: Dictionary = original.duplicate(true)
	model["wave"] = model.get("wave_total", 30)
	model["boss"] = {"present": false}
	main.call("_refresh", model)
	_fit_and_settle(main)
	var zone: Rect2 = (main.get("_content") as Control).get_global_rect()
	var ground := _arena_rect(main)
	var silhouette := ground.grow_individual(270.0 * view.scale.x, 370.0 * view.scale.y, 270.0 * view.scale.x, 100.0 * view.scale.y)
	assert_eq(view.position, start_position, "no move from ordinary wave to final wave")
	assert_eq(view.scale, start_scale, "no zoom from ordinary wave to final wave")
	assert_true(zone.grow(1.0).encloses(silhouette), "boss visual envelope fits above the spawn feet without HUD overlap")
	assert_lte(view.scale.x, 1.0)
	var reveal_position := view.position
	var reveal_scale := view.scale
	model["boss"] = {"present": true, "hp": 300, "max_hp": 600, "enraged": true}
	main.call("_refresh", model)
	_fit_and_settle(main)
	assert_eq(view.position, reveal_position, "no second jump at boss reveal")
	assert_eq(view.scale, reveal_scale)
	model["run_mode"] = "FARM"
	model["wave"] = int(model.get("wave_total", 30)) + 1
	model["boss"] = {"present": false}
	main.call("_refresh", model)
	_fit_and_settle(main)
	assert_true(bool(main.get("_boss_safe_fit")), "automatic same-stage farm keeps already composed view")
	var menu := model.duplicate(true)
	menu["app_state"] = "MENU"
	main.call("_refresh",menu)
	main.call("_refresh",model)
	_fit_and_settle(main)
	assert_false(bool(main.get("_boss_safe_fit")), "a newly started boss-free farm uses normal fit")
	main.call("_refresh", menu)
	await wait_process_frames(3)
	main.call("_refresh", original)
	await wait_process_frames(3)
	_fit_and_settle(main)
	assert_true(bool(main.get("_boss_safe_fit")), "a new conquest starts with reserved boss fit")
	zone = (main.get("_content") as Control).get_global_rect()
	assert_true(zone.grow(1.0).encloses(_arena_rect(main)))
	(main.get("_game") as MvpGame).stop_run()


func test_closed_pack_loot_updates_count_and_first_open_and_equip_use_committed_data() -> void:
	var main: Control = await _running_main()
	if main == null:
		return
	var game: MvpGame = main.get("_game")
	# Keep this composition test deterministic; explicit game.step() still
	# follows the normal authoritative boundary action path.
	game.clock().set_process(false)
	var button := main.find_child("CombatInventory", true, false) as Button
	assert_not_null(button)
	if button == null:
		game.stop_run()
		return
	button.grab_focus()
	assert_true(button.has_focus())
	var signature: String = String(main.get("_layout_signature"))
	var bar: ProgressBar = (main.get("_hud_controls") as Dictionary)["player_hp_bar"]
	var before_count: int = game.get_read_model()["inventory"].size()
	assert_null(main.find_child("PackAndEquipment", true, false))
	# Deterministic loot admission fixture in the isolated profile; no
	# dependence on RNG, enemy drops or synthetic replacement UI models.
	var item: InventoryAdmitResult = game._inventory.admit(&"iron_falchion")
	assert_true(item.is_accepted())
	if not item.is_accepted():
		game.stop_run()
		return
	main.call("_refresh", game.get_read_model())
	# Styling only (UI-B): the in-combat Pack button now reads "PACK n / cap".
	assert_eq(button.text, "PACK  %d / 24" % (before_count + 1))
	assert_eq(String(main.get("_layout_signature")), signature)
	assert_same((main.get("_hud_controls") as Dictionary)["player_hp_bar"], bar)
	assert_same(main.find_child("CombatInventory", true, false), button)
	assert_true(button.has_focus(), "closed-pack loot does not steal focus")
	assert_null(main.find_child("PackAndEquipment", true, false), "no hidden pack allocated")

	button.pressed.emit()
	await wait_process_frames(2)
	var panel := main.find_child("PackAndEquipment", true, false) as Control
	assert_not_null(panel, "first open constructs the current pack")
	if panel == null:
		game.stop_run()
		return
	assert_true(panel.is_visible_in_tree())
	var equip := panel.find_child("Equip_%s" % item.item_instance_id, true, false) as Button
	assert_not_null(equip, "newly admitted item is available on first open")
	if equip == null:
		game.stop_run()
		return
	assert_false(equip.disabled)
	assert_eq(((panel.find_child("CapacityChip", true, false) as Control).get_child(0) as Label).text, "%d / 24" % (before_count + 1))
	assert_true(game.get_read_model()["equipment"].get("weapon", {}).is_empty())
	equip.pressed.emit()
	assert_true(game.get_read_model()["equipment"].get("weapon", {}).is_empty(), "queued equip is not an early commit")
	assert_true(game.step().ran)
	await wait_process_frames(2)
	var committed: Dictionary = game.get_read_model()
	assert_eq(String(committed["equipment"].get("weapon", {}).get("item_instance_id", "")), item.item_instance_id)
	assert_eq(String(committed["equipment"].get("weapon", {}).get("template_id", "")), "iron_falchion")
	assert_eq(committed["inventory"].size(), before_count)
	# The replaced panel can have an auto-generated name while the old
	# sibling awaits queue_free(). Inspect the actual active panel.
	assert_false(is_instance_valid(panel), "the pre-equip panel is freed")
	panel = main.get("_inventory_panel") as Control
	assert_not_null(panel, "the open pack remains mounted after the committed equip")
	if is_instance_valid(panel):
		assert_true(bool(main.get("_inventory_open")))
		assert_true(panel.is_inside_tree())
		assert_same(panel.get_parent(), main.get("_content"))
		assert_true(panel.is_visible_in_tree())
		assert_false(panel.is_queued_for_deletion())
		assert_null(panel.find_child("Equip_%s" % item.item_instance_id, true, false), "equipped item leaves the pack rows")
		assert_not_null(panel.find_child("Unequip_weapon", true, false), "committed weapon appears in its slot")
		assert_eq(((panel.find_child("CapacityChip", true, false) as Control).get_child(0) as Label).text, "%d / 24" % before_count)
		main.call("_toggle_inventory")
		assert_false(bool(main.get("_inventory_open")))
		assert_null(main.get("_inventory_panel"), "closing clears the active pack reference")
		assert_false(panel.visible, "closing immediately hides the active pack")
		await wait_process_frames(2)
		assert_false(is_instance_valid(panel), "closing frees the actual refreshed pack")
	game.stop_run()


func test_camera_fit_connection_is_destroyed_with_the_scene() -> void:
	var main: Control = await _running_main()
	if main == null:
		return
	main.call("_request_arena_fit")
	assert_true(bool(main.get("_arena_fit_queued")))
	assert_true(get_tree().process_frame.is_connected(Callable(main,"_fit_after_layout")))
	# Actual immediate destruction before the scheduled frame is intentional:
	# the old suspended await used to resume an already-destroyed script.
	main.free()
	await wait_process_frames(2)
	assert_false(is_instance_valid(main))
