extends GutTest
## Live read model publishes the skill-tree preview facts from the existing profile row.
## EXT-60: v4 world records.
const V2Shape = preload("res://tests/integration/V101_LOOP_SAVE/v2_shape.gd")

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


func _open(rank1: bool = true) -> Dictionary:
	var d := ValidationResult.new()
	var runtime := V101W2RewardComposer.create_rank1_candidate(d) if rank1 \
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
	if cleared:
		row["world_progress"] = V2Shape.cleared_world(int(row["world_progress"]["areas"]["area_01"]["next_wave"]))
	row["mastery_by_family"] = bank.duplicate(true)
	var points := AttributeAllocation.earned_for(level, AttributeAllocation.BASE)
	row["earned_attribute_points"] = points
	row["unspent_attribute_points"] = points
	var saved := game.profile_store.save_snapshot(SaveSnapshot.create(candidate))
	assert_true(saved.succeeded(), saved.diagnostics.summary())
	return saved.succeeded()


func test_fresh_profile_reports_zero_mastery_and_gate_not_met() -> void:
	if not _guard():
		return
	var fixture := _open()
	if fixture.is_empty():
		return
	var model: Dictionary = (fixture.game as MvpGame).get_read_model()
	assert_eq(model["mastery_by_family"], {})
	assert_ne(model["foundation_state"], "durable_clear")
	assert_eq(model["rank1_gate_met"], false)
	assert_false(SkillTreeModel.project(model)["gate"]["met"])


func test_saved_clear_at_level_30_meets_gate_and_reading_is_pure() -> void:
	if not _guard() or not _seed(30, {"dagger": 480000, "sword": 5000}, &"item_5", true):
		return
	var fixture := _open()
	if fixture.is_empty():
		return
	var game: MvpGame = fixture.game
	var runtime: V101ProfileRuntime = fixture.runtime
	var before: Dictionary = runtime.snapshot().duplicate(true)
	var status_before: Dictionary = runtime.first_advancement_status().duplicate(true)
	var model: Dictionary = game.get_read_model()
	assert_eq(model["mastery_by_family"], {"dagger": 480000, "sword": 5000})
	assert_eq(model["foundation_state"], "durable_clear")
	assert_eq(model["rank1_gate_met"], true)
	assert_true(SkillTreeModel.project(model)["gate"]["met"])
	model["mastery_by_family"]["dagger"] = 1
	game.get_read_model()["mastery_by_family"].clear()
	assert_eq(game.get_read_model()["mastery_by_family"], {"dagger": 480000, "sword": 5000}, "returned copies are detached")
	assert_eq(runtime.snapshot(), before, "reading mutates no profile state")
	assert_eq(runtime.first_advancement_status(), status_before, "the status read is pure")


func test_cleared_but_unsaved_checkpoint_does_not_meet_gate_until_saved() -> void:
	if not _guard() or not _seed(30, {"sword": 5000}, &"item_5", false):
		return
	var fixture := _open()
	if fixture.is_empty():
		return
	var game: MvpGame = fixture.game
	var runtime: V101ProfileRuntime = fixture.runtime
	var first: Dictionary = game.get_read_model()
	assert_eq(first["foundation_state"], "not_cleared")
	var attempt := int(runtime.selected_row()["attempt_counter"])
	var unlocks: Array[StringName] = [&"area_01", &"area_02"]
	runtime.note_conquest_completion(attempt, WaveFixture.FINAL_WAVE, unlocks)
	assert_eq(game.get_read_model()["foundation_state"], "not_cleared", "EXT-05: the Warden gives no credit")
	unlocks.append(&"area_03")
	for area: StringName in [&"area_02", &"area_03"]:
		runtime.note_conquest_completion(attempt, 21, unlocks, area)
	assert_true(runtime.has_checkpoint_changes(), "fixture is an unsaved clear")
	var pending: Dictionary = game.get_read_model()
	assert_eq(pending["foundation_state"], "pending_save")
	assert_eq(pending["rank1_gate_met"], false)
	var gate: Dictionary = SkillTreeModel.project(pending)["gate"]
	assert_false(gate["met"], "teaser follows the durable gate")
	assert_eq(gate["foundation"], &"pending")
	assert_true(runtime.checkpoint_current().succeeded())
	var saved: Dictionary = game.get_read_model()
	assert_eq(saved["foundation_state"], "durable_clear")
	assert_true(SkillTreeModel.project(saved)["gate"]["met"])


func test_skill_tree_profession_mapping_is_exact_trial_family_bijection() -> void:
	var ids: Array[StringName] = []
	var families: Array[StringName] = []
	for row: Dictionary in SkillTreeModel.PROFESSIONS:
		var profession: StringName = row["id"]
		var family: StringName = row["family"]
		assert_false(ids.has(profession), "duplicate profession id")
		assert_false(families.has(family), "duplicate trial family")
		assert_true(V101ItemTemplate.TRIAL_FAMILIES.has(family), "mapping uses a non-trial family")
		assert_eq(V101ItemTemplate.FAMILY_CLASSES.get(family, &""), profession,
			"skill-tree family/class pairing stays aligned")
		ids.append(profession)
		families.append(family)
	assert_eq(families.size(), V101ItemTemplate.TRIAL_FAMILIES.size(), "no trial family is omitted")
	for family: StringName in V101ItemTemplate.TRIAL_FAMILIES:
		assert_true(families.has(family), "trial family missing from skill tree: " + String(family))
