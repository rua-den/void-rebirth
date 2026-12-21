extends "res://game/presentation/mvp/mvp_main.gd"
## Export-excluded adapter: test harnesses deliberately supply the store or
## typed runtime before adding the original scene to a tree. Never a CLI lane.

var _fixture_store: ProfileSaveStore
var _fixture_runtime: V101ProfileRuntime
var _fixture_set := false
var _fixture_used := false


func inject_fixture(stock_store: ProfileSaveStore, typed_runtime: V101ProfileRuntime) -> bool:
	if is_inside_tree() or _fixture_set or _fixture_used or (stock_store == null) == (typed_runtime == null):
		return false
	_fixture_store = stock_store
	_fixture_runtime = typed_runtime
	_fixture_set = true
	return true


func _bind_entry_profile(diag: ValidationResult) -> void:
	var supplied := _fixture_store if _fixture_runtime == null else _fixture_runtime.bound_store()
	if not diag.is_valid() or not _fixture_set or _fixture_used or profile_store != null \
			or v101_profile_runtime != null or not _isolated_store(supplied):
		_problem(diag, "Use exactly one explicit test fixture in the bootstrap runner's disposable save root.")
		profile_store = null
		v101_profile_runtime = null
		return
	_fixture_used = true
	profile_store = _fixture_store
	v101_profile_runtime = _fixture_runtime


## Historical typed W1 composition for independently targeted regressions.
## The store is inert until the caller explicitly initializes a facade.
static func make_w1(diag: ValidationResult) -> V101ProfileRuntime:
	if _isolated_root().is_empty() or not diag.is_valid():
		_problem(diag, "Historical W1 fixtures require a disposable test root.")
		return null
	var catalog := V101W1BattleContent.item_catalog()
	var store := ProfileSaveStore.create_v101(catalog, diag)
	if store == null:
		return null
	var pilot := V101ConquestRewards.create_representative_pilot(catalog, diag)
	return V101ProfileRuntime.create(store, catalog, diag, pilot) if pilot != null else null


## Historical W2 test packet. A test may explicitly inject its +20 or other
## regression-only pilot; a null supplied pilot means the historical no-loot fixture.
static func make_legacy_w2(pilot: V101ConquestRewards.Pilot, diag: ValidationResult,
		policy: V101W2PlaytestPolicy = null) -> V101ProfileRuntime:
	if _isolated_root().is_empty() or not diag.is_valid():
		_problem(diag, "Historical W2 fixtures require a disposable test root.")
		return null
	var selected := policy if policy != null else V101W2PlaytestPolicy.create_owner_kit(diag)
	if selected == null or not diag.is_valid():
		return null
	if selected.save_directory() != V101W2PlaytestPolicy.SAVE_DIRECTORY:
		_problem(diag, "Historical fixture cannot bind the current reward-save namespace.")
		return null
	return V101ProfileRuntime.create_playtest(selected, diag, pilot)


static func _isolated_store(store: ProfileSaveStore) -> bool:
	var root := _isolated_root()
	if root.is_empty() or store == null or not store.save_directory.begins_with("user://"):
		return false
	var path := ProjectSettings.globalize_path(store.save_directory).simplify_path()
	return path.begins_with(root + "/")


static func _isolated_root() -> String:
	var name := String(ProjectSettings.get_setting("application/config/custom_user_dir_name", ""))
	var prefix := "void-rebirth-test-"
	var suffix := name.trim_prefix(prefix)
	var actual := ProjectSettings.globalize_path("user://").simplify_path().trim_suffix("/")
	var expected := OS.get_environment("VOID_BOOTSTRAP_ISOLATED_USER").simplify_path().trim_suffix("/")
	if not bool(ProjectSettings.get_setting("application/config/use_custom_user_dir", false)) \
			or not name.begins_with(prefix) or suffix.length() != 12 or not expected.is_absolute_path() \
			or actual != expected or actual.get_file() != name:
		return ""
	for index in range(suffix.length()):
		if not "0123456789abcdef".contains(suffix[index]):
			return ""
	return actual


static func _problem(diag: ValidationResult, detail: String) -> void:
	diag.add(ValidationResult.CODE_OUT_OF_RANGE, "test_fixture", "launch", detail)
