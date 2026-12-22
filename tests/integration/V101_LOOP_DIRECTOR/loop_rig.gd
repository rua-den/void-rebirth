extends GutTest
## Shared rig for the Loop Director runtime tests. Real runtime, store, facade and simulation;
## only enemy and player deaths are forced through their own combat states. Saves are written
## only inside the pinned runner's disposable namespace.

const DIRECTORY := V101W2PlaytestPolicy.REWARD_SAVE_DIRECTORY
const MODE := preload("res://game/application/loop/loop_director_state.gd").Mode
const FRAME := 0.25

var _owns: bool = false
var _games: Array[MvpGame] = []
var _events: Array[Dictionary] = []


func _guard() -> bool:
	var name := String(ProjectSettings.get_setting("application/config/custom_user_dir_name", ""))
	var suffix := name.trim_prefix("void-rebirth-test-")
	var actual := ProjectSettings.globalize_path("user://").simplify_path().trim_suffix("/")
	var expected := OS.get_environment("VOID_BOOTSTRAP_ISOLATED_USER").simplify_path().trim_suffix("/")
	var safe := bool(ProjectSettings.get_setting("application/config/use_custom_user_dir", false)) \
		and name.begins_with("void-rebirth-test-") and suffix.length() == 12 and suffix.is_valid_hex_number() \
		and expected.is_absolute_path() and actual == expected and actual.get_file() == name
	assert_true(safe, "Use only the pinned runner's disposable save namespace.")
	if not safe:
		return false
	for path: String in [DIRECTORY, V101W2PlaytestPolicy.SAVE_DIRECTORY, ProfileSaveStore.V101_DIRECTORY, "user://saves/"]:
		var empty := not DirAccess.dir_exists_absolute(path) or DirAccess.get_files_at(path).is_empty()
		assert_true(empty, "Existing save: " + path)
		if not empty:
			return false
	_owns = true
	return true


func before_each() -> void:
	_events.clear()


func after_each() -> void:
	for game: MvpGame in _games:
		game.session.dispose()
	_games.clear()
	if not _owns:
		return
	if DirAccess.dir_exists_absolute(DIRECTORY):
		for name: String in DirAccess.get_files_at(DIRECTORY):
			DirAccess.remove_absolute(DIRECTORY + name)
	_owns = false


## Area 01 as shipped plus a second playable area that requires it, joined by data only.
func _two_areas() -> WorldCatalog:
	var first := AreaDefinition.create(&"area_01", 0, true, "The Hollow Reach")
	var second := AreaDefinition.create(&"area_02", 1, true, "Hollow Marsh")
	second.unlock_requires_area_id = &"area_01"
	return WorldCatalog.create([first, second])


## A cold composition over whatever the disposable namespace currently holds.
func _open(catalog: WorldCatalog = null) -> MvpGame:
	var diag := ValidationResult.new()
	var runtime := V101W2RewardComposer.create_approved(diag)
	assert_not_null(runtime, diag.summary())
	var game := MvpGame.new(null, catalog, null, Callable(), runtime)
	_games.append(game)
	assert_true(game.host_loop())
	var opened := game.initialize()
	assert_true(opened.has_profile(), opened.diagnostics.summary())
	game.clock().set_process(false)
	game.event_published.connect(func(event: Dictionary): _events.append(event))
	return game


func _close(game: MvpGame) -> void:
	game.session.dispose()
	_games.erase(game)


## Fresh character with the trial Sword equipped and the given stored facts, then a cold reopen.
## `edit` receives the selected character row.
func _fresh(catalog: WorldCatalog = null, level: int = 30, edit: Callable = Callable()) -> MvpGame:
	var game := _open(catalog)
	assert_true(game.equip(&"item_1", game._v101.revision()).accepted)
	var candidate := game._v101.snapshot()
	var row: Dictionary = candidate["characters"][String(game._v101.selected_id())]
	row["level"] = level
	var points := AttributeAllocation.earned_for(level, AttributeAllocation.BASE)
	row["earned_attribute_points"] = points
	row["unspent_attribute_points"] = points
	if edit.is_valid():
		edit.call(row)
	var saved := game.profile_store.save_snapshot(SaveSnapshot.create(candidate))
	assert_true(saved.succeeded(), saved.diagnostics.summary())
	_close(game)
	return _open(catalog)


static func _area_01_cleared(row: Dictionary) -> void:
	var world: Dictionary = row["world_progress"]
	world["areas"]["area_01"] = {"next_wave": 30, "cleared": true, "boss_clears": 1}
	world["area_unlocks"] = ["area_01", "area_02"]
	world["foundation_complete"] = true


static func _both_cleared(row: Dictionary) -> void:
	_area_01_cleared(row)
	row["world_progress"]["areas"]["area_02"] = {"next_wave": 21, "cleared": true, "boss_clears": 1}


static func _boss_next(row: Dictionary) -> void:
	row["world_progress"]["areas"]["area_01"]["next_wave"] = 30


func _start(game: MvpGame) -> void:
	var result := game.start_run(game._v101.revision())
	assert_true(result.accepted, str(result))


func _strike(game: MvpGame, source: ActorRef, target: ActorRef) -> bool:
	var state := game.session.host().actor_state(target)
	if state == null:
		return false
	var hit := DamageRequest.create_v101(source, target, StatBlock.create(1, 10000, 0),
		DamageRequest.PHYSICAL, StatRegistry.BPS)
	return state.apply_damage(hit).killed


func _kill_enemies(game: MvpGame) -> void:
	for entry: CombatantSnapshot in game.snapshot().actors:
		if entry.team == Combatant.Team.ENEMY:
			_strike(game, game._player, entry.actor.actor)


## Steps with every enemy struck down until `done` holds, running frame boundaries.
func _win_until(game: MvpGame, done: Callable, limit: int = 6000) -> bool:
	for index: int in limit:
		if done.call():
			return true
		if game.app_state == MvpGame.AppState.RUNNING:
			_kill_enemies(game)
			game.step()
		game.advance_loop(0.0)
	return done.call()


func _die(game: MvpGame) -> void:
	assert_eq(game.app_state, MvpGame.AppState.RUNNING)
	var player := game._player
	assert_true(_strike(game, ActorRef.create(player.generation, 999999), player), "The blow is lethal.")
	game.step()
	assert_eq(game.app_state, MvpGame.AppState.FAILED)


## Frames until the countdown has run out and its command was delivered.
func _wait_countdown(game: MvpGame) -> void:
	for index: int in 40:
		if game.app_state != MvpGame.AppState.FAILED:
			return
		game.advance_loop(FRAME)


func _mode(game: MvpGame) -> int:
	return game.loop.state.mode


func _record(game: MvpGame) -> Dictionary:
	return game._v101.loop_director_record()


## What a cold reader of the save file sees.
func _stored_record(game: MvpGame) -> Dictionary:
	var diag := ValidationResult.new()
	var primary := game.profile_store.capture_verified_v101_primary(diag)
	assert_not_null(primary, diag.summary())
	if primary == null:
		return {}
	return primary.data()["characters"][String(game._v101.selected_id())]["loop"]["director"]


func _count_events(type: String) -> int:
	return _events.filter(func(event: Dictionary) -> bool: return event.get("type") == type).size()
