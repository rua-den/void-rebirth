extends "res://tests/integration/V101_LOOP_DIRECTOR/loop_rig.gd"
## Shared rig for the Milestone and Bounty runtime tests: the real MvpGame on the area catalog,
## its reward composer and save store, inside the runner's disposable namespace.


func _boot(level: int = 1, edit: Callable = Callable()) -> MvpGame:
	return _fresh(AreaCatalog.live(), level, edit)


func _reopen(game: MvpGame) -> MvpGame:
	_close(game)
	return _open(AreaCatalog.live())


func _stored_row(game: MvpGame) -> Dictionary:
	var diag := ValidationResult.new()
	var primary := game.profile_store.capture_verified_v101_primary(diag)
	assert_not_null(primary, diag.summary())
	if primary == null:
		return {}
	return primary.data()["characters"][String(game._v101.selected_id())]


func _row(game: MvpGame) -> Dictionary:
	return game._v101.snapshot()["characters"][String(game._v101.selected_id())]


func _gold(game: MvpGame) -> int:
	return int(_row(game)["wallet"]["gold"])


func _milestones(game: MvpGame) -> Array:
	return _row(game)["collection"]["milestones"]


func _unlock_events(id: String) -> int:
	return _events.filter(func(event: Dictionary) -> bool:
		return event.get("type") == "milestone_unlocked" and event.get("id") == id).size()


## Kills until `count` reward receipts were published.
func _kill_until_rewards(game: MvpGame, count: int) -> void:
	assert_true(_win_until(game, func() -> bool: return _count_events("enemy_reward") >= count),
		"%d rewards" % count)


## Blocks every save: the store cannot create its temporary file over a directory.
func _block_saves() -> void:
	DirAccess.make_dir_recursive_absolute(DIRECTORY + "profile.json.tmp")


func _unblock_saves() -> void:
	DirAccess.remove_absolute(DIRECTORY + "profile.json.tmp")


func _stored_texts() -> Array[String]:
	var out: Array[String] = []
	for name: String in DirAccess.get_files_at(DIRECTORY):
		out.append(FileAccess.get_file_as_string(DIRECTORY + name))
	return out
