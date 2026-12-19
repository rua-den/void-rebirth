extends GutTest
## Live read model publishes the skill-tree preview facts from the existing profile row.

const DIRECTORY := V101W2PlaytestPolicy.REWARD_SAVE_DIRECTORY

const SkillTreeModel = preload("res://game/presentation/screens/skill_tree/skill_tree_model.gd")

var _owns: bool = false
var _games: Array[MvpGame] = []


func _guard() -> bool:
	var name := String(ProjectSettings.get_setting("application/config/custom_user_dir_name", ""))
	var suffix := name.trim_prefix("void-rebirth-test-")
	var actual := ProjectSettings.globalize_path("user://").simplify_path().trim_suffix("/")
	var expected := OS.get_environment("VOID_BOOTSTRAP_ISOLATED_USER").simplify_path().trim_suffix("/")
	var safe := bool(ProjectSettings.get_setting("application/config/use_custom_user_dir", false)) \
		and name.begins_with("void-rebirth-test-") and suffix.length() == 12 and suffix.is_valid_hex_number() \
		and expected.is_absolute_path() and actual == expected and actual.get_file() == name
	assert_true(safe, "Use only the runner's disposable save namespace.")
	if not safe:
		return false
	for path: String in [DIRECTORY, V101W2PlaytestPolicy.SAVE_DIRECTORY, ProfileSaveStore.V101_DIRECTORY, "user://saves/"]:
		if DirAccess.dir_exists_absolute(path) and not DirAccess.get_files_at(path).is_empty():
			fail_test("Existing save in " + path)
			return false
	_owns = true
	return true


func after_each() -> void:
	for game: MvpGame in _games:
		game.session.dispose()
	_games.clear()
	if not _owns:
		return
	for name: String in [ProfileSaveStore.FILE_NAME, ProfileSaveStore.BACKUP_NAME, ProfileSaveStore.TEMP_NAME]:
		if FileAccess.file_exists(DIRECTORY + name):
			DirAccess.remove_absolute(DIRECTORY + name)
	_owns = false


func _open(enable_mastery: bool = true) -> Dictionary:
	var d := ValidationResult.new()
	var runtime := V101W2RewardComposer.create_mastery_candidate(d) if enable_mastery \
		else V101W2RewardComposer.create_approved(d)
	assert_not_null(runtime, d.summary())
	if runtime == null:
		return {}
	var game := MvpGame.new(null, null, null, Callable(), runtime)
	_games.append(game)
	var opened := game.initialize()
	assert_true(opened.has_profile(), opened.diagnostics.summary())
	game.clock().set_process(false)
	return {"game": game, "runtime": runtime} if opened.has_profile() else {}


func _seed(level: int, bank: Dictionary, item: StringName, cleared: bool) -> bool:
	var fixture := _open(false)
	if fixture.is_empty():
		return false
	var game: MvpGame = fixture.game
	var runtime: V101ProfileRuntime = fixture.runtime
	var equipped := game.equip(item, runtime.revision())
	assert_true(equipped.get("accepted", false), str(equipped))
	if not equipped.get("accepted", false):
		return false
	var candidate := runtime.snapshot()
	var row: Dictionary = candidate["characters"][String(runtime.selected_id())]
	row["run_seed"] = 2
	row["level"] = level
	row["exp"] = 0
	row["world_progress"]["conquest_complete"] = cleared
	if cleared:
		row["world_progress"]["area_unlocks"] = ["area_01", "area_02"]
	row["mastery_by_family"] = bank.duplicate(true)
	var points := AttributeAllocation.earned_for(level, AttributeAllocation.BASE)
	row["earned_attribute_points"] = points
	row["unspent_attribute_points"] = points
	var saved := game.profile_store.save_snapshot(SaveSnapshot.create(candidate))
	assert_true(saved.succeeded(), saved.diagnostics.summary())
	return saved.succeeded()


func test_fresh_profile_reports_zero_mastery_and_no_clear() -> void:
	if not _guard():
		return
	var fixture := _open(false)
	if fixture.is_empty():
		return
	var model: Dictionary = (fixture.game as MvpGame).get_read_model()
	assert_true(model.has("mastery_by_family"))
	assert_eq(model["mastery_by_family"], {})
	assert_eq(model["foundation_cleared"], false)


func test_seeded_bank_and_clear_are_reported_and_reading_is_pure() -> void:
	if not _guard() or not _seed(30, {"dagger": 480000, "sword": 5000}, &"item_5", true):
		return
	var fixture := _open(false)
	if fixture.is_empty():
		return
	var game: MvpGame = fixture.game
	var model: Dictionary = game.get_read_model()
	assert_eq(model["mastery_by_family"], {"dagger": 480000, "sword": 5000})
	assert_eq(model["foundation_cleared"], true)
	var projection := SkillTreeModel.project(model)
	assert_eq(projection["gate"]["met"], true, "level 30 and clear")
	var before: Dictionary = (fixture.runtime as V101ProfileRuntime).snapshot().duplicate(true)
	model["mastery_by_family"]["dagger"] = 1
	game.get_read_model()["mastery_by_family"].clear()
	assert_eq(game.get_read_model()["mastery_by_family"], {"dagger": 480000, "sword": 5000}, "returned copies are detached")
	assert_eq((fixture.runtime as V101ProfileRuntime).snapshot(), before, "reading mutates no profile state")
