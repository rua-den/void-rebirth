extends GutTest
## W3-11 shared fixture: a promoted Warrior on the real rewarded runtime, in the pinned runner's
## disposable user root. Mockup profile data only.

const DIRECTORY := V101W2PlaytestPolicy.REWARD_SAVE_DIRECTORY
const HERO: StringName = &"char_1"
const CAREERS: Dictionary = {&"warrior": &"sword", &"archer": &"slingshot", &"wizard": &"wand",
	&"brawler": &"gloves", &"assassin": &"dagger"}

var _owns := false
var _games: Array[MvpGame] = []


func _guard() -> bool:
	var name := String(ProjectSettings.get_setting("application/config/custom_user_dir_name", ""))
	var actual := ProjectSettings.globalize_path("user://").simplify_path().trim_suffix("/")
	var expected := OS.get_environment("VOID_BOOTSTRAP_ISOLATED_USER").simplify_path().trim_suffix("/")
	var safe := bool(ProjectSettings.get_setting("application/config/use_custom_user_dir", false)) \
		and name.begins_with("void-rebirth-test-") and expected.is_absolute_path() and actual == expected
	assert_true(safe, "Use only the pinned runner's disposable user root.")
	if not safe or (DirAccess.dir_exists_absolute(DIRECTORY) and not DirAccess.get_files_at(DIRECTORY).is_empty()):
		assert_false(safe, "Existing prepared profile directory.")
		return false
	_owns = true
	return true


func after_each() -> void:
	_close()
	if not _owns:
		return
	_wipe()
	_owns = false


func _close() -> void:
	for game: MvpGame in _games:
		game.session.dispose()
	_games.clear()


func _wipe() -> void:
	for name: String in DirAccess.get_files_at(DIRECTORY):
		DirAccess.remove_absolute(DIRECTORY + name)


func _open() -> MvpGame:
	var diag := ValidationResult.new()
	var runtime := V101W2RewardComposer.create_rank1_candidate(diag)
	assert_not_null(runtime, diag.summary())
	var game := MvpGame.new(null, AreaCatalog.live(), null, Callable(), runtime)
	_games.append(game)
	game.host_loop()
	runtime.offline.utc_now = func(): return 1700000000
	var loaded := game.initialize()
	assert_true(loaded.has_profile(), loaded.diagnostics.summary())
	game.clock().set_process(false)
	return game


func _reopen() -> MvpGame:
	_close()
	return _open()


## Writes an edited copy of the current profile and reopens on it.
func _edit(game: MvpGame, change: Callable) -> MvpGame:
	var data := game._v101.snapshot()
	change.call(data["characters"]["char_1"])
	var saved := game.profile_store.save_snapshot(SaveSnapshot.create(data))
	assert_true(saved.succeeded(), saved.diagnostics.summary())
	return _reopen()


func _weapon(game: MvpGame, family: StringName) -> StringName:
	for row: Dictionary in game._v101.menu_projection()["inventory"]:
		if row["weapon_family"] == String(family):
			return StringName(row["item_instance_id"])
	return &""


## A Base Lv.30 with its class weapon, promoted through the menu commands.
func _promote(profession: StringName = &"warrior") -> MvpGame:
	var game := _open()
	var weapon := _weapon(game, CAREERS[profession])
	assert_true(game.equip(weapon, game._v101.revision()).accepted, game.last_message)
	game = _edit(game, func(row: Dictionary) -> void:
		row["level"] = 30
		row["exp"] = 0
		row["earned_attribute_points"] = 145
		row["unspent_attribute_points"] = 145
		var world: Dictionary = row["world_progress"]
		for id: String in ["area_01", "area_02", "area_03"]:
			world["areas"][id] = {"next_wave": 30 if id == "area_01" else 21, "cleared": true, "boss_clears": 1}
		world["area_unlocks"] = ["area_01", "area_02", "area_03"]
		world["foundation_complete"] = true)
	var offer := game.request_first_advancement(HERO, profession, game._v101.revision())
	assert_true(offer.get("accepted", false), str(offer))
	assert_true(game.confirm_first_advancement(offer.get("action_id", 0)).accepted, game.last_message)
	return game


## A promoted character at `level` holding `learned` and `loadout`, with the matching points.
func _build(level: int, learned: Dictionary, loadout: Array, profession: StringName = &"warrior") -> MvpGame:
	var game := _promote(profession)
	return _edit(game, func(row: Dictionary) -> void:
		row["level"] = level
		row["exp"] = 0
		row["earned_attribute_points"] = AttributeAllocation.earned_for(level, AttributeAllocation.RANK_1)
		row["unspent_attribute_points"] = row["earned_attribute_points"]
		row["learned_skills"] = learned
		row["skill_loadout"] = loadout
		row["skill_points"] = level - 30 - SkillPointLedger.spent_for(
			V101SkillCatalog.for_class(profession), learned))


func _scope(game: MvpGame) -> Dictionary:
	var model := game.get_read_model()
	return {"character_id": model["selected_character_id"], "profile_revision": model["profile_revision"]}


func _command(game: MvpGame, operation: StringName, skill: StringName = &"", slot: int = -1) -> Dictionary:
	return game.skill_command(operation, skill, slot, _scope(game))


func _ok(game: MvpGame, operation: StringName, skill: StringName = &"", slot: int = -1) -> void:
	var revision := game._v101.revision()
	var result := _command(game, operation, skill, slot)
	assert_true(result.accepted, "%s %s: %s" % [operation, skill, result.reason])
	assert_eq([game._v101.revision(), game._v101.durable_revision()], [revision + 1, revision + 1])


## Everything a refusal must leave alone: memory, revision and both files.
func _durable(game: MvpGame) -> Array:
	return [game._v101.snapshot(), game._v101.revision(),
		FileAccess.get_file_as_bytes(DIRECTORY + ProfileSaveStore.FILE_NAME),
		FileAccess.get_file_as_bytes(DIRECTORY + ProfileSaveStore.BACKUP_NAME)]


func _start(game: MvpGame) -> bool:
	var started := game.start_run(game._v101.revision())
	assert_true(started.accepted, "%s %s" % [started, game.last_message])
	game.clock().set_process(false)
	return started.accepted


func _live(game: MvpGame) -> ActorCombatState:
	return game.session.host().actor_state(game.director.player)


func _rage(game: MvpGame) -> int:
	return game.session.host().class_resource_amount(game.director.player)


## Steps until `done` answers true for a step's events; false when the run ends or `limit` passes.
func _step_until(game: MvpGame, done: Callable, limit: int = 5400) -> bool:
	for ignored: int in limit:
		var result := game.step()
		if result == null:
			return false
		if done.call(result):
			return true
	return false


func _hero_started(game: MvpGame, result: StepResult, category: StringName) -> SimEvent:
	for event: SimEvent in result.events:
		if (event.type == SimEvent.ACTION_STARTED and event.actor.equals(game.director.player)
				and event.action_category == category):
			return event
	return null


## Exercise a skill through the real reward profile, menu commands and host auto-cast.
func _check_wave5_cast(profession: StringName, level: int, skill: StringName,
		prerequisite: StringName = &"") -> void:
	if not _guard():
		return
	var learned := {} if prerequisite == &"" else {String(prerequisite): 4}
	var game := _build(level, learned, [], profession)
	_ok(game, &"learn", skill)
	_ok(game, &"set_slot", skill, 0)
	game = _reopen()
	if not _start(game):
		return
	var started := [false]
	assert_true(_step_until(game, func(result: StepResult) -> bool:
		var cast := _hero_started(game, result, ActionDef.CLASS_ACTIVE)
		if cast != null and cast.action_def_id == skill:
			started[0] = true
		return started[0] and result.events.any(func(event: SimEvent) -> bool:
			return (event.type == SimEvent.ATTACK_HIT and event.action_def_id == skill
				and event.actor.equals(game.director.player)))), "%s casts and hits at Lv.%d" % [skill, level])
