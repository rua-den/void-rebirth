extends GutTest
## P0-WP04: the wave-boundary checkpoint runs off-frame on a detached snapshot, writes the same
## bytes as the synchronous path, and never reports durability before the worker is joined.
## Deterministic: every join is an explicit wait()/wait_async(); nothing sleeps.

const DIR_ASYNC := "user://saves_v101/test_async_checkpoint_a/"
const DIR_SYNC := "user://saves_v101/test_async_checkpoint_s/"
const MAIN = preload("res://game/presentation/mvp/mvp_main.tscn")
const Fixture = preload("res://tests/support/v101_mvp_scene_fixture.gd")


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


func _catalog() -> Dictionary:
	var t := V101ItemTemplate.new()
	t.template_id = &"fixture_sword"
	t.slot_id = &"weapon"
	t.weapon_family_id = &"sword"
	t.class_eligibility = [&"base", &"warrior"]
	t.allowed_quality_ids = [&"bronze"]
	t.affix_pool_id = &"fixture_pool"
	t.main_roll_rules = [ItemRollRule.create(&"bronze", &"", &"physical_atk", &"flat", 10, 30)]
	t.affix_rules = [ItemRollRule.create(&"bronze", &"fixture_hp", &"max_hp", &"flat", 1, 5)]
	return {t.template_id: t}


func _profile(last: String = "char_1") -> Dictionary:
	var p := V101ProfileSaveCodec.new_profile()
	p["next_character_counter"] = 3
	p["last_character_id"] = last
	for id: String in ["char_1", "char_2"]:
		p["characters"][id] = V101ProfileSaveCodec.new_character(id, 123)
	p["next_item_counter"] = 2
	p["shared_stash"] = ["item_1"]
	p["item_instances"] = {"item_1": {"instance_id": "item_1", "template_id": "fixture_sword",
		"quality_id": "bronze", "roll_schema_version": 1,
		"enhancement": 0, "spent_cogs": 0, "locked": false,
		"main_stats": [{"stat_id": "physical_atk", "kind": "flat", "value": 23}],
		"affixes": [{"affix_id": "fixture_hp", "stat_id": "max_hp", "kind": "flat", "value": 4}]}}
	return p


func _store(dir: String) -> ProfileSaveStore:
	var diag := ValidationResult.new()
	var store := ProfileSaveStore.create_v101(_catalog(), diag, dir)
	assert_true(diag.is_valid(), diag.summary())
	return store


func _clean(dir: String) -> void:
	DirAccess.make_dir_recursive_absolute(dir)
	for file: String in DirAccess.get_files_at(dir):
		DirAccess.remove_absolute(dir + file)


func _bytes(dir: String, name: String) -> String:
	return FileAccess.get_file_as_string(dir + name) if FileAccess.file_exists(dir + name) else "<missing>"


func before_each() -> void:
	_clean(DIR_ASYNC)
	_clean(DIR_SYNC)


var _scene_store: ProfileSaveStore
var _scene_view: SubViewport


func _release_scene_save() -> void:
	if _scene_store != null:
		_scene_store.wait_async()
		_scene_store = null
	if _scene_view != null and is_instance_valid(_scene_view):
		_scene_view.free() # The scene (and its autosave clock) must be gone before its files are removed.
	_scene_view = null
	for name: String in [ProfileSaveStore.FILE_NAME, ProfileSaveStore.BACKUP_NAME, ProfileSaveStore.TEMP_NAME]:
		if FileAccess.file_exists(V101W2PlaytestPolicy.REWARD_SAVE_DIRECTORY + name):
			DirAccess.remove_absolute(V101W2PlaytestPolicy.REWARD_SAVE_DIRECTORY + name)


func after_each() -> void:
	_release_scene_save()
	_clean(DIR_ASYNC)
	_clean(DIR_SYNC)
	DirAccess.remove_absolute(DIR_ASYNC)
	DirAccess.remove_absolute(DIR_SYNC)


func test_snapshot_is_detached_and_bytes_equal_the_synchronous_path() -> void:
	var old := _profile()
	var next := _profile("char_2")
	var sync := _store(DIR_SYNC)
	assert_true(sync.save_snapshot(SaveSnapshot.create(old)).succeeded())
	assert_true(sync.save_snapshot(SaveSnapshot.create(next)).succeeded())
	var store := _store(DIR_ASYNC)
	assert_true(store.save_snapshot(SaveSnapshot.create(old)).succeeded())
	var live := _profile("char_2")
	var done: Array[SaveResult] = []
	var handle := store.begin_async_checkpoint(SaveSnapshot.create(live),
		func(r: SaveResult) -> void: done.append(r))
	assert_not_null(handle)
	live["last_character_id"] = "char_1" # Later mutation must not leak into the boundary snapshot.
	live["characters"]["char_1"]["attempt_counter"] = 77
	assert_true(done.is_empty(), "Completion is main-thread only and never before a join.")
	assert_false(handle.is_committed(), "In flight is not durable.")
	handle.wait()
	assert_eq(done.size(), 1)
	assert_true(handle.is_committed(), done[0].diagnostics.summary())
	assert_eq(_bytes(DIR_ASYNC, ProfileSaveStore.FILE_NAME), _bytes(DIR_SYNC, ProfileSaveStore.FILE_NAME))
	assert_eq(_bytes(DIR_ASYNC, ProfileSaveStore.BACKUP_NAME), _bytes(DIR_SYNC, ProfileSaveStore.BACKUP_NAME))
	assert_false(store.has_pending_async())
	handle.wait() # Idempotent join.
	assert_eq(done.size(), 1)


func test_newer_checkpoint_supersedes_an_unstarted_older_one() -> void:
	var store := _store(DIR_ASYNC)
	assert_true(store.save_snapshot(SaveSnapshot.create(_profile())).succeeded())
	var order: Array[String] = []
	var first := store.begin_async_checkpoint(SaveSnapshot.create(_profile("char_2")),
		func(_r: SaveResult) -> void: order.append("first"))
	var older := _profile("char_1")
	older["characters"]["char_1"]["attempt_counter"] = 5
	var skipped := store.begin_async_checkpoint(SaveSnapshot.create(older),
		func(_r: SaveResult) -> void: order.append("skipped"))
	var newest_profile := _profile("char_2")
	newest_profile["characters"]["char_2"]["attempt_counter"] = 9
	var newest := store.begin_async_checkpoint(SaveSnapshot.create(newest_profile),
		func(_r: SaveResult) -> void: order.append("newest"))
	assert_true(skipped.superseded)
	store.wait_async()
	assert_eq(order, ["first", "newest"], "A superseded checkpoint never writes or completes.")
	assert_true(first.is_committed())
	assert_true(newest.is_committed())
	assert_false(skipped.is_committed())
	assert_eq(_store(DIR_ASYNC).load_snapshot().snapshot.duplicate_data(), V101ProfileSaveCodec.decode(
		FileAccess.get_file_as_string(DIR_ASYNC + ProfileSaveStore.FILE_NAME), _catalog())["data"])
	assert_eq(_store(DIR_ASYNC).load_snapshot().snapshot.data["characters"]["char_2"]["attempt_counter"], 9)


func test_synchronous_store_calls_drain_the_pending_write_first() -> void:
	var store := _store(DIR_ASYNC)
	assert_true(store.save_snapshot(SaveSnapshot.create(_profile())).succeeded())
	var handle := store.begin_async_checkpoint(SaveSnapshot.create(_profile("char_2")))
	var loaded := store.load_snapshot()
	assert_true(handle.is_committed(), "load_snapshot joins the writer before any read.")
	assert_eq(loaded.snapshot.data["last_character_id"], "char_2")


func test_boundary_step_in_the_real_scene_is_not_durable_until_committed() -> void:
	var view := SubViewport.new()
	view.size = Vector2i(1280, 720)
	add_child(view)
	var main := MAIN.instantiate() as Control
	main.set_script(Fixture)
	var diag := ValidationResult.new()
	var runtime := V101W2RewardComposer.create_mastery_candidate(diag)
	assert_not_null(runtime, diag.summary())
	assert_true(bool(main.call("inject_fixture", null, runtime)), diag.summary())
	view.add_child(main)
	await get_tree().process_frame
	var game: MvpGame = main.get("_game")
	game.async_boundary_checkpoint = true # Fixture scenes stay synchronous; opt in explicitly here.
	game.equip("item_1", runtime.revision())
	game.start_run(runtime.revision())
	game.clock().set_process(false)
	var host := game.session.host()
	var player := game.director.player
	var src: Array[IntentSource] = host.get("_sources")
	for item: IntentSource in src.duplicate():
		if item is EnemyChaseSource:
			src.erase(item)
	var store := runtime.bound_store()
	_scene_store = store
	_scene_view = view
	var boundary := false
	for i in 3000:
		for a: CombatantSnapshot in host.snapshot().actors:
			if a.team == Combatant.Team.ENEMY:
				var body := host.actor_state(a.actor.actor)
				body.apply_damage(DamageRequest.create_v101(player, a.actor.actor,
					StatBlock.create(1, body.hp() * 20 + 5000, 0), DamageRequest.PHYSICAL, StatRegistry.BPS))
		game.step()
		if store.has_pending_async():
			boundary = true
			assert_true(runtime.has_checkpoint_changes(), "A write in flight is NOT durable.")
			break
	assert_true(boundary, "A wave boundary started an async checkpoint.")
	store.wait_async()
	assert_false(runtime.has_checkpoint_changes(), "Committed after the join.")
	var diag2 := ValidationResult.new()
	var proof := store.capture_verified_v101_primary(diag2)
	assert_not_null(proof, diag2.summary())
	assert_eq(proof.data(), runtime.snapshot(), "Durable file equals the committed in-memory profile.")
