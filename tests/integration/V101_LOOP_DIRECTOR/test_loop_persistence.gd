extends "res://tests/integration/V101_LOOP_DIRECTOR/loop_rig.gd"
## Round 4: untouched quit writes nothing, failed first START, hint after progress, a gate opened
## by level is stored, and a refused plan's message.

const ViewModel = preload("res://game/presentation/hud/loop_view_model.gd")
const CombatHud = preload("res://game/presentation/hud/combat_hud.gd")

const FILE := DIRECTORY + "profile.json"


func _files() -> Dictionary:
	var out: Dictionary = {}
	for name: String in DirAccess.get_files_at(DIRECTORY):
		out[name] = FileAccess.get_sha256(DIRECTORY + name)
	return out


func _wipe() -> void:
	for name: String in DirAccess.get_files_at(DIRECTORY):
		DirAccess.remove_absolute(DIRECTORY + name)


## A synthetic v2 QA save (mockup data) written by the v2 codec, in the live namespace.
const V2_FIXTURE := "res://tests/integration/V101_LOOP_SAVE/fixtures/v2_before_warden.json"


func _write_v2() -> void:
	DirAccess.make_dir_recursive_absolute(DIRECTORY)
	var file := FileAccess.open(FILE, FileAccess.WRITE)
	file.store_string(FileAccess.get_file_as_string(V2_FIXTURE))
	file.close()


func test_quit_from_an_untouched_menu_leaves_a_v2_save_byte_identical() -> void:
	if not _guard():
		return
	_write_v2()
	var before := _files()
	var game := _open()
	assert_eq(game.app_state, MvpGame.AppState.MENU)
	assert_true(game.request_focus_checkpoint().succeeded())
	assert_true(game.request_quit_checkpoint().succeeded())
	assert_eq(_files(), before, "No write, no backup, no profile.v2.json.")
	_close(game)
	game = _open()
	_start(game)
	assert_true(game.request_quit_checkpoint().succeeded())
	assert_eq(FileAccess.get_sha256(DIRECTORY + "profile.v2.json"), before["profile.json"], "Original kept.")
	assert_ne(FileAccess.get_sha256(FILE), before["profile.json"])


func test_failed_first_start_restores_the_record() -> void:
	if not _guard():
		return
	var game := _fresh(null, 30, func(row: Dictionary):
		row["loop"]["director"]["settings"]["resume_on_launch"] = true)
	var before := _record(game).duplicate(true)
	game.profile_store.fault_hook = func(stage: String) -> bool: return stage == "after_temp_verify"
	assert_false(game.start_run(game._v101.revision()).accepted)
	assert_eq(_record(game), before)
	game.profile_store.fault_hook = Callable()
	assert_true(game.request_quit_checkpoint().succeeded())
	assert_eq(_stored_record(game)["last_state"], "IDLE_MENU")
	_close(game)
	game = _open()
	assert_false(game.resume_on_launch().accepted)


## Rule: the hint clears on a completed wave or farm cycle in the area whose deaths raised it.
func test_hint_stays_in_the_fallback_farm_and_clears_after_progress_in_the_area() -> void:
	if not _guard():
		return
	var game := _fresh(null, 30, func(row: Dictionary):
		row["loop"]["director"]["settings"]["retry_limit"] = 0)
	_start(game)
	_die(game)
	assert_eq(String(game.loop.state.hint_id), "get_stronger")
	assert_true(game.retry().accepted)
	assert_eq(String(game.loop.state.hint_id), "get_stronger", "Retrying is not progress.")
	assert_true(_win_until(game, func() -> bool: return game.director.run.wave == 2))
	assert_eq(String(game.loop.state.hint_id), "")


func test_farm_cycles_elsewhere_do_not_clear_the_hint() -> void:
	if not _guard():
		return
	var game := _fresh(_two_areas(), 30, func(row: Dictionary):
		_area_01_cleared(row)
		row["loop"]["director"]["settings"]["retry_limit"] = 0)
	assert_true(game.select_area(&"area_02").accepted)
	_start(game)
	_die(game)
	_wait_countdown(game)
	game.advance_loop(0.0)
	assert_eq(game.selected_area_id, &"area_01")
	assert_true(_win_until(game, func() -> bool: return game.director.run.cycle >= 3))
	assert_eq(String(game.loop.state.hint_id), "get_stronger")


func test_a_gate_opened_by_level_is_stored_and_resumes_after_a_quit() -> void:
	if not _guard():
		return
	var catalog := AreaCatalog.production()
	var gate: int = catalog.find(&"area_02").unlock_min_level
	var game := _fresh(catalog, gate, func(row: Dictionary):
		_area_01_cleared(row)
		row["world_progress"]["area_unlocks"] = ["area_01"]
		row["loop"]["director"]["settings"]["resume_on_launch"] = true)
	_start(game)
	assert_true(game.loop_go(game.get_read_model()["loop"]["scope"]).accepted)
	assert_true(_win_until(game, func() -> bool: return game.selected_area_id == &"area_02"))
	assert_true(game.request_quit_checkpoint().succeeded())
	assert_eq(_stored_record(game)["last_area"], "area_02")
	assert_eq(_stored_record(game)["last_state"], "CONQUEST")
	assert_has(game._v101.loop_world()["area_unlocks"], "area_02")
	_close(game)
	game = _open(AreaCatalog.production())
	assert_eq(game.selected_area_id, &"area_02")
	assert_true(game.resume_on_launch().accepted)
	assert_eq(game._world_selection.active_area_id, &"area_02")


func test_a_refused_plan_names_the_area_instead_of_a_save_error() -> void:
	if not _guard():
		return
	var game := _fresh(null, 30, _area_01_cleared)
	_start(game)
	var command := game.loop.farm_command()
	command["area"] = &"area_09"
	game._run_loop_command(command)
	assert_eq(game.last_message, "area_09 is not available yet.")
	assert_eq(game.app_state, MvpGame.AppState.RUNNING)


func test_countdown_footer_replaces_older_and_stock_failure_messages() -> void:
	if not _guard():
		return
	var model := {"app_state": "FAILED", "loop": {"mode": "RETRY_COUNTDOWN"}}
	assert_eq(ViewModel.footer(model), "Run failed. It restarts by itself; RETRY starts now.")
	model["loop"]["mode"] = "IDLE_MENU"
	assert_eq(ViewModel.footer(model), "", "Without a countdown the stock failure line stays.")
	model["loop"]["hint_id"] = "get_stronger"
	assert_eq(ViewModel.footer(model), "Run failed. Press RETRY, or Return to menu to change gear.")


func test_cleared_area_plate_says_what_follows() -> void:
	if not _guard():
		return
	var model := {"run_mode": "CONQUEST", "run_phase": "INTERMISSION", "wave": 30, "wave_total": 30}
	assert_true(CombatHud.area_cleared(model))
	assert_eq(CombatHud._wave_text(model), "AREA CLEARED")
	assert_eq(CombatHud.hostiles_text(model), "FARMING NEXT")
	model["wave"] = 12
	assert_eq(CombatHud.hostiles_text(model), "NEXT WAVE")
