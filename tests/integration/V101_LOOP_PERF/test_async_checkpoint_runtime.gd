extends GutTest
## P0-WP04 fix round: runtime/application-level behavior of the off-frame boundary write.

const MAIN = preload("res://game/presentation/mvp/mvp_main.tscn")
const Fixture = preload("res://tests/support/v101_mvp_scene_fixture.gd")

var _store: ProfileSaveStore
var _view: SubViewport
var _fired: Array[bool] = []


## These tests delete profile files in the real reward save directory, so they only
## run when user:// is the pinned runner's disposable root.
func should_skip_script():
	var name := String(ProjectSettings.get_setting("application/config/custom_user_dir_name", ""))
	var suffix := name.trim_prefix("void-rebirth-test-")
	var actual := ProjectSettings.globalize_path("user://").simplify_path().trim_suffix("/")
	var expected := OS.get_environment("VOID_BOOTSTRAP_ISOLATED_USER").simplify_path().trim_suffix("/")
	var safe := bool(ProjectSettings.get_setting("application/config/use_custom_user_dir", false)) \
		and name.begins_with("void-rebirth-test-") and suffix.length() == 12 and suffix.is_valid_hex_number() \
		and expected.is_absolute_path() and actual == expected and actual.get_file() == name
	return false if safe else "Refusing to run: user:// is not the pinned runner's disposable save root."


func _release() -> void:
	if _store != null:
		_store.fault_hook = Callable()
		_store.wait_async()
		_store = null
	_fired.clear()
	if _view != null and is_instance_valid(_view):
		_view.free()
	_view = null
	for name: String in [ProfileSaveStore.FILE_NAME, ProfileSaveStore.BACKUP_NAME, ProfileSaveStore.TEMP_NAME]:
		if FileAccess.file_exists(V101W2PlaytestPolicy.REWARD_SAVE_DIRECTORY + name):
			DirAccess.remove_absolute(V101W2PlaytestPolicy.REWARD_SAVE_DIRECTORY + name)


func after_each() -> void:
	_release()


func _open(fixture: bool) -> Control:
	_view = SubViewport.new()
	_view.size = Vector2i(1280, 720)
	add_child(_view)
	var main := MAIN.instantiate() as Control
	if fixture:
		main.set_script(Fixture)
		var diag := ValidationResult.new()
		var runtime := V101W2RewardComposer.create_mastery_candidate(diag)
		assert_not_null(runtime, diag.summary())
		assert_true(bool(main.call("inject_fixture", null, runtime)), diag.summary())
	_view.add_child(main)
	await get_tree().process_frame
	return main


## Drives a real run with the async flag until a wave boundary write is in flight.
func _to_boundary(game: MvpGame, runtime: V101ProfileRuntime, first: bool = true, hook: Callable = Callable()) -> bool:
	if first:
		game.async_boundary_checkpoint = true
		game.equip("item_1", runtime.revision())
		game.start_run(runtime.revision())
		game.clock().set_process(false)
	if hook.is_valid():
		runtime.bound_store().fault_hook = hook
	var host := game.session.host()
	var player := game.director.player
	var src: Array[IntentSource] = host.get("_sources")
	for item: IntentSource in src.duplicate():
		if item is EnemyChaseSource:
			src.erase(item)
	_store = runtime.bound_store()
	for i in 3000:
		for a: CombatantSnapshot in host.snapshot().actors:
			if a.team == Combatant.Team.ENEMY:
				var body := host.actor_state(a.actor.actor)
				body.apply_damage(DamageRequest.create_v101(player, a.actor.actor,
					StatBlock.create(1, body.hp() * 20 + 5000, 0), DamageRequest.PHYSICAL, StatRegistry.BPS))
		game.step()
		if _store.has_pending_async():
			return true
	return false


func _runtime_of(main: Control) -> V101ProfileRuntime:
	return main.get("v101_profile_runtime")


func test_real_launch_enables_async_and_injected_fixture_does_not() -> void:
	var product := await _open(false)
	assert_true(product.get("_product_composed_runtime"))
	assert_true((product.get("_game") as MvpGame).async_boundary_checkpoint)
	_release()
	var injected := await _open(true)
	assert_false(injected.get("_product_composed_runtime"))
	assert_false((injected.get("_game") as MvpGame).async_boundary_checkpoint)


func test_failed_boundary_write_is_visible_stays_dirty_and_retries() -> void:
	var main := await _open(true)
	var game: MvpGame = main.get("_game")
	var runtime := _runtime_of(main)
	# Fail the first boundary write (installed after the start-of-run saves).
	var hook := func(p: String) -> bool:
		if p == "after_temp_verify":
			_fired.append(true)
			return true
		return false
	assert_true(await _to_boundary(game, runtime, true, hook))
	assert_true(_store.has_pending_async(), "The current case reached a pending boundary write.")
	_store.wait_async()
	assert_true(not _fired.is_empty(), "The current case's fault fired before the join.")
	game.poll_async_checkpoint()
	assert_true(game.save_notice.begins_with("Save failed"), game.save_notice)
	assert_eq(game.last_message, game.save_notice)
	assert_true(runtime.has_checkpoint_changes(), "A failed write stays dirty.")
	_store.fault_hook = Callable()
	var retry := runtime.checkpoint_current()
	assert_true(retry.succeeded(), retry.diagnostics.summary())
	assert_false(runtime.has_checkpoint_changes())
	game.poll_async_checkpoint()


func test_failure_superseded_by_a_successful_sync_checkpoint_shows_no_notice() -> void:
	var main := await _open(true)
	var game: MvpGame = main.get("_game")
	var runtime := _runtime_of(main)
	var hook := func(p: String) -> bool:
		if p == "after_temp_verify":
			_fired.append(true)
			return true
		return false
	assert_true(await _to_boundary(game, runtime, true, hook))
	_store.wait_async() # Failure completes and is queued, not yet surfaced.
	_store.fault_hook = Callable()
	var saved := runtime.checkpoint_current()
	assert_true(saved.succeeded(), saved.diagnostics.summary())
	game.save_notice = ""
	game.poll_async_checkpoint()
	assert_eq(game.save_notice, "", "No false Save failed after a later success.")
	assert_false(runtime.has_checkpoint_changes())


func test_late_older_completion_cannot_regress_durability_or_retire_guard() -> void:
	var main := await _open(true)
	var game: MvpGame = main.get("_game")
	var runtime := _runtime_of(main)
	assert_true(await _to_boundary(game, runtime))
	_store.wait_async()
	var durable := runtime.durable_revision()
	var ok := SaveResult.new()
	ok.status = SaveResult.STATUS_OK
	var before := runtime.snapshot()
	runtime._on_async_checkpoint(ok, 0, true, 5, {"poison": true})
	assert_eq(runtime.durable_revision(), durable, "An older revision never lowers durable_revision.")
	assert_eq(runtime.snapshot(), before, "Stale retire guard never swaps the profile.")


func test_sync_entries_drain_a_write_in_flight() -> void:
	var main := await _open(true)
	var game: MvpGame = main.get("_game")
	var runtime := _runtime_of(main)
	assert_true(await _to_boundary(game, runtime))
	runtime.select_character(runtime.selected_id(), runtime.revision(), false, ValidationResult.new())
	assert_false(_store.has_pending_async(), "Menu/commit entries join the write before building a candidate.")
	game.poll_async_checkpoint()
	assert_true(runtime.durable_revision() <= runtime.revision())
	# A reward may land after the snapshot revision; the synchronous checkpoint then settles it.
	assert_true(runtime.checkpoint_current().succeeded())
	assert_false(runtime.has_checkpoint_changes())


func test_focus_checkpoint_drains_a_write_in_flight() -> void:
	var main := await _open(true)
	var game: MvpGame = main.get("_game")
	var runtime := _runtime_of(main)
	assert_true(await _to_boundary(game, runtime))
	var saved := game.request_focus_checkpoint()
	assert_false(_store.has_pending_async(), "Focus drains the write first.")
	assert_true(saved.succeeded() or saved.diagnostics.has_code(&"checkpoint_busy"))


func test_quit_checkpoint_drains_a_write_in_flight() -> void:
	var main := await _open(true)
	var game: MvpGame = main.get("_game")
	var runtime := _runtime_of(main)
	assert_true(await _to_boundary(game, runtime))
	var saved := game.request_quit_checkpoint()
	assert_false(_store.has_pending_async(), "Quit drains the write first.")
	assert_true(saved.succeeded() or saved.diagnostics.has_code(&"checkpoint_busy"))


func test_conquest_completion_joins_boundary_before_world_progress_mutation() -> void:
	var main := await _open(true)
	var game: MvpGame = main.get("_game")
	var runtime := _runtime_of(main)
	assert_true(await _to_boundary(game, runtime))
	var attempt := int(runtime.selected_row()["attempt_counter"])
	runtime.note_conquest_completion(attempt, 2)
	assert_false(_store.has_pending_async(), "Completion joins the boundary write before reading the profile.")
	assert_eq(int(runtime.selected_row()["world_progress"]["next_wave"]), 3)
	assert_true(runtime.has_checkpoint_changes(), "World progress remains dirty until its own checkpoint.")


func test_failed_boundary_is_joined_before_conquest_mutation_and_can_retry() -> void:
	var main := await _open(true)
	var game: MvpGame = main.get("_game")
	var runtime := _runtime_of(main)
	var hook := func(p: String) -> bool:
		if p == "after_temp_verify":
			_fired.append(true)
			return true
		return false
	assert_true(await _to_boundary(game, runtime, true, hook))
	assert_true(_store.has_pending_async(), "The current case reached a pending boundary write.")
	var attempt := int(runtime.selected_row()["attempt_counter"])
	runtime.note_conquest_completion(attempt, 2)
	assert_false(_store.has_pending_async(), "Failed boundary is joined before mutation.")
	assert_true(not _fired.is_empty(), "The current case's fault fired before the mutation join.")
	assert_eq(int(runtime.selected_row()["world_progress"]["next_wave"]), 3)
	assert_true(runtime.has_checkpoint_changes(), "A failed boundary and new world progress remain dirty.")
	_store.fault_hook = Callable()
	assert_true(runtime.checkpoint_current().succeeded())
	assert_false(runtime.has_checkpoint_changes())


func test_retired_scope_joins_boundary_before_receipt_compaction() -> void:
	var main := await _open(true)
	var game: MvpGame = main.get("_game")
	var runtime := _runtime_of(main)
	assert_true(await _to_boundary(game, runtime))
	assert_true(_store.has_pending_async(), "The current case reached a pending boundary write.")
	var receipts_before := int(runtime.selected_row()["reward_claim_ids"].size())
	assert_gt(receipts_before, 0, "Retirement requires a positive receipt frontier.")
	# _to_boundary drives the real WAVE_COMPLETED retirement callback before
	# starting its boundary checkpoint. The pending snapshot must therefore carry
	# the exact positive receipt frontier observed above.
	assert_eq(int(runtime.get("_closed_receipt_prefix")), receipts_before,
		"Retirement closes the full receipt frontier before the join.")
	assert_true(_store.has_pending_async(), "Retirement checkpoint is pending before its join.")
	var director: ConquestDirector = game.director
	var event := ConquestEvent.new()
	event.type = ConquestEvent.WAVE_COMPLETED
	event.character_id = runtime.selected_id()
	event.attempt_id = director.run.attempt_id
	event.session_generation = director.session.generation()
	event.wave = director.run.wave
	event.cycle = director.run.cycle
	runtime.note_retired_reward_scope(event, director)
	assert_false(_store.has_pending_async(), "Retirement callback joins the pending checkpoint.")
	assert_eq(int(runtime.get("_closed_receipt_prefix")), 0,
		"Successful async retirement clears the closed frontier after joining.")
	assert_eq(int(runtime.selected_row()["reward_claim_ids"].size()), 0,
		"Checkpoint compaction removes exactly the retired receipt prefix.")
	assert_false(runtime.has_checkpoint_changes())


func test_live_filter_can_only_be_switched_off_in_run() -> void:
	var main := await _open(true)
	var game: MvpGame = main.get("_game")
	var runtime := _runtime_of(main)
	var hero := runtime.selected_id()
	game.equip("item_1", runtime.revision())
	var revision := runtime.revision()
	assert_string_contains(runtime.codex_model().preview, "salvage below")
	assert_eq(runtime.revision(), revision)
	assert_true(game.codex_command(&"filter", "on", hero, revision))
	game.start_run(runtime.revision())
	assert_true(runtime.filter_enabled())
	assert_false(game.codex_command(&"filter", "off", hero, revision))
	assert_true(game.codex_command(&"filter", "off", hero, runtime.revision()))
	assert_false(runtime.filter_enabled())
	assert_false(game.codex_command(&"filter", "on", hero, runtime.revision()))
