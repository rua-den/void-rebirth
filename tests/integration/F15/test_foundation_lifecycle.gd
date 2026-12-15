extends GutTest
## Attempt construction failures must leave no authoritative work running.
## Test injection is confined to this file; save v1 and attempt numbering stay real.

var _game: MvpGame
var _dir: String
var _factory_mode: StringName = &"valid"


func before_each() -> void:
	_dir = "user://foundation_lifecycle_%d" % Time.get_ticks_usec()
	_factory_mode = &"valid"
	_game = MvpGame.new(ProfileSaveStore.create(_dir), null, null, _make_source)
	assert_true(_game.initialize().has_profile())
	assert_true(_game.select_character(&"warrior").accepted)


func after_each() -> void:
	_game.director.detach()
	_game.session.dispose()


func _make_source(class_id: StringName, actor: ActorRef, diagnostics: ValidationResult) -> Variant:
	match _factory_mode:
		&"null":
			return null
		&"wrong_type":
			return 7
		&"reject_retry":
			# Deliberate fault injection: the director refuses a non-increasing attempt.
			_game.director.run.attempt_id = _game.session.attempt_id()
	return IdlePlayerSourceFactory.create(class_id, actor, diagnostics)


func _assert_clean() -> void:
	assert_false(_game.session.is_running())
	assert_true(_game.snapshot().actors.is_empty())
	assert_eq(_game.session.spawner().pending_count(), 0)
	assert_eq(_game.session.host().stepped.get_connections().size(), 0)
	assert_eq(_game.session.host().bookkeeping_sizes()["pending"], 0)
	assert_eq(_game.clock().advance_frame(1.0), 0)
	assert_true(_game._player.is_none())
	assert_eq(_game._run_character_id, &"")
	assert_false(_game._pending_checkpoint)
	assert_true(_game._visual_projection.positions_empty())


func _assert_reserved(expected: int) -> void:
	assert_eq(int(_game._character_record(&"warrior").attempt_counter), expected)
	var loaded: SaveLoadResult = _game.profile_store.load_snapshot()
	assert_true(loaded.has_profile())
	if loaded.has_profile():
		var row: Dictionary = loaded.snapshot.duplicate_data()["characters"]["player_warrior"]
		assert_eq(int(row.attempt_counter), expected, "reservation stays durable")


func test_null_and_wrong_type_factories_abort_and_never_reuse_attempt() -> void:
	var expected := 0
	for mode: StringName in [&"null", &"wrong_type"]:
		_factory_mode = mode
		expected += 1
		var result: Dictionary = _game.start_run()
		assert_false(result.accepted)
		assert_eq(result.reason, &"simulation_start_failed")
		assert_eq(_game.app_state, MvpGame.AppState.MENU)
		assert_eq(_game._world_selection.app_state, WorldSelectionService.AppState.MENU)
		_assert_clean()
		_assert_reserved(expected)
	_factory_mode = &"valid"
	assert_true(_game.start_run().accepted)
	assert_eq(_game.session.attempt_id(), expected + 1)
	assert_not_null(_game.step())
	assert_true(_game.stop_run().accepted)


func test_invalid_player_registration_and_initial_wave_failure_cleanup() -> void:
	_game.arena_definition.player_start = Vector2(INF, 0)
	assert_false(_game.start_run().accepted)
	_assert_clean()
	_assert_reserved(1)
	_game.arena_definition.player_start = Vector2.ZERO
	var errors: Array[String] = []
	_game.director.report_error = func(message: String) -> void: errors.append(message)
	_game.director.schedule_override = [WaveEntry.create(&"w1c0s0", &"missing_enemy", 1)]
	_game.director.schedule_override[0].edge = ArenaDefinition.EDGE_TOP
	_game.director.schedule_override[0].t = 0.5
	assert_false(_game.start_run().accepted, "synchronous wave setup failure must not publish RUNNING")
	assert_false(errors.is_empty())
	_assert_clean()
	_assert_reserved(2)
	assert_eq(_game._world_selection.app_state, WorldSelectionService.AppState.MENU)
	_game.director.schedule_override.clear()
	assert_true(_game.start_run().accepted)
	assert_eq(_game.session.attempt_id(), 3)
	assert_true(_game.stop_run().accepted)


func test_retry_factory_director_and_spawn_failures_are_recoverable() -> void:
	assert_true(_game.start_run().accepted)
	_game._player_state()._hp = 0
	_game.step()
	assert_eq(_game.app_state, MvpGame.AppState.FAILED)
	var failed_wave: int = _game.director.run.wave
	var expected := 1
	for mode: StringName in [&"null", &"reject_retry"]:
		_factory_mode = mode
		expected += 1
		assert_false(_game.retry().accepted)
		assert_eq(_game.app_state, MvpGame.AppState.FAILED)
		assert_true(_game.director.is_failed())
		assert_eq(_game.director.run.wave, failed_wave)
		_assert_clean()
		_assert_reserved(expected)
	_factory_mode = &"valid"
	var errors: Array[String] = []
	_game.director.report_error = func(message: String) -> void: errors.append(message)
	_game.director.schedule_override = [WaveEntry.create(&"w1c0s0", &"missing_enemy", 1)]
	_game.director.schedule_override[0].edge = ArenaDefinition.EDGE_TOP
	_game.director.schedule_override[0].t = 0.5
	expected += 1
	assert_false(_game.retry().accepted, "director.retry can fail during wave construction")
	assert_false(errors.is_empty())
	_assert_clean()
	_assert_reserved(expected)
	assert_eq(_game.app_state, MvpGame.AppState.FAILED)
	assert_eq(_game.director.run.wave, failed_wave)
	_game.director.schedule_override.clear()
	assert_true(_game.retry().accepted)
	assert_eq(_game.session.attempt_id(), expected + 1)
	assert_eq(_game.director.run.wave, failed_wave)
	assert_not_null(_game.step())
	assert_true(_game.stop_run().accepted)
