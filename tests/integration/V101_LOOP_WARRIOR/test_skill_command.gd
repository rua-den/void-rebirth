extends "res://tests/integration/V101_LOOP_WARRIOR/skill_case.gd"
## W3-11: MvpGame.skill_command, its refusal order and the frozen skill_build read model.

const CRY := "warrior_war_cry"
const SLASH := "warrior_rending_slash"


func _refused(game: MvpGame, reason: StringName, operation: StringName, skill: StringName,
		slot: int, scope: Dictionary) -> void:
	var before := _durable(game)
	var result := game.skill_command(operation, skill, slot, scope)
	assert_false(result.accepted)
	assert_eq(result.reason, reason, "%s %s" % [operation, skill])
	assert_eq(_durable(game), before, "unchanged: " + reason)


func test_the_build_read_model_and_the_four_operations() -> void:
	if not _guard():
		return
	var game := _build(60, {}, [])
	var live: Array = ["warrior_war_cry", "warrior_iron_skin", "warrior_whirl", "warrior_maelstrom", "warrior_rending_slash",
		"warrior_bloodlust", "warrior_rampage", "warrior_endless_rampage", "warrior_earthsplitter", "warrior_tremor", "warrior_seismic_ring", "warrior_fault_line"]
	assert_eq(game.get_read_model()["skill_build"], {"profession": "warrior", "rank_id": "rank_1", "level": 60, "points": 30,
		"learned": {}, "loadout": [], "available": live, "revision": game._v101.revision(),
		"character_id": String(HERO), "weapon_family": "sword",
		"mastery_by_family": game._v101.snapshot()["characters"][String(HERO)]["mastery_by_family"],
		"known_capstones": [], "skill_books": 0, "respec_cost": 3000, "gold": 500})
	_ok(game, &"learn", &"warrior_war_cry")
	_ok(game, &"rank_up", &"warrior_war_cry")
	_ok(game, &"learn", &"warrior_rending_slash")
	_ok(game, &"set_slot", &"warrior_war_cry", 0)
	_ok(game, &"set_slot", &"warrior_rending_slash", 1)
	var build: Dictionary = game.get_read_model()["skill_build"]
	assert_eq([build["learned"], build["loadout"], build["points"], build["available"]],
		[{"warrior_war_cry": 2, "warrior_rending_slash": 1},
		["warrior_war_cry", "warrior_rending_slash"], 27, live])
	_ok(game, &"clear_slot", &"", 0)
	assert_eq(game.get_read_model()["skill_build"]["loadout"], ["warrior_rending_slash"])
	var accepted := game._v101.snapshot()
	assert_eq(_reopen()._v101.snapshot(), accepted)


func test_refusals_keep_their_order_and_change_nothing() -> void:
	if not _guard():
		return
	var game := _build(31, {}, [])
	var good := _scope(game)
	var stale := {"character_id": good["character_id"], "profile_revision": good["profile_revision"] - 1}
	var other := {"character_id": "char_9", "profile_revision": stale["profile_revision"]}
	# Each case is also wrong for every later step, so the earlier check must answer.
	for scope: Dictionary in [{}, {"character_id": "char_9"}, {"profile_revision": 1},
			{"character_id": 1, "profile_revision": 1}]:
		_refused(game, &"not_available", &"learn", &"warrior_tremor", -1, scope)
	var diag := ValidationResult.new()
	assert_false(game._v101.menu_skill(&"learn", &"warrior_tremor", -1, &"char_9", 0, false, diag))
	assert_eq(diag.issues[0].code, V101ProfileItems.CODE_BOUNDARY, "boundary before character")
	diag = ValidationResult.new()
	assert_false(game._v101.menu_skill(&"learn", &"warrior_tremor", -1, &"char_9", 0, true, diag))
	assert_eq(diag.issues[0].field_path, "skills", "character before revision")
	_refused(game, V101LoadoutTransaction.CODE_SCOPE, &"learn", &"warrior_tremor", -1, other)
	_refused(game, V101LoadoutTransaction.CODE_SCOPE, &"learn", &"warrior_tremor", -1, stale)
	_refused(game, SkillPointLedger.LEVEL_TOO_LOW, &"learn", &"warrior_tremor", -1, good)
	_refused(game, SkillPointLedger.UNKNOWN_SKILL, &"learn", &"warrior_nope", -1, good)
	_refused(game, SkillPointLedger.LEVEL_TOO_LOW, &"learn", &"warrior_whirl", -1, good)
	_refused(game, SkillPointLedger.NOT_LEARNED, &"rank_up", &"warrior_war_cry", -1, good)
	_refused(game, SkillLoadoutRules.NOT_LEARNED, &"set_slot", &"warrior_war_cry", 0, good)
	_refused(game, SkillLoadoutRules.BAD_SLOT, &"clear_slot", &"", 0, good)
	if not _start(game):
		return
	_refused(game, V101ProfileItems.CODE_BOUNDARY, &"learn", &"warrior_war_cry", -1, _scope(game))
	assert_true(game.return_to_menu().accepted, game.last_message)


func test_a_failed_save_rolls_back_and_the_retry_spends_once() -> void:
	if not _guard():
		return
	var game := _build(31, {}, [])
	var store := game.profile_store
	var before := game._v101.snapshot()
	var revision := game._v101.revision()
	for phase: String in ["after_temp_write", "after_temp_verify"]:
		store.fault_hook = func(at: String) -> bool: return at == phase
		assert_false(_command(game, &"learn", &"warrior_war_cry").accepted, phase)
		assert_eq([game._v101.snapshot(), game._v101.revision()], [before, revision], phase)
	store.fault_hook = Callable()
	_ok(game, &"learn", &"warrior_war_cry")
	game = _reopen()
	assert_eq([game._v101.selected_row()["learned_skills"], game._v101.selected_row()["skill_points"]],
		[{"warrior_war_cry": 1}, 0])


func _loadout_refused(game: MvpGame, ordered: Array, scope: Dictionary, reason: StringName) -> void:
	var before := _durable(game)
	var durable_revision := game._v101.durable_revision()
	var result := game.apply_skill_loadout(ordered, scope)
	assert_false(result.accepted)
	assert_eq(result.reason, reason)
	assert_eq(_durable(game), before, "row, live revision and both saved files")
	assert_eq(game._v101.durable_revision(), durable_revision)


func test_ordered_loadout_saves_once_and_binds_in_order_after_reopen() -> void:
	if not _guard():
		return
	var game := _build(40, {CRY: 1, SLASH: 1}, [CRY, SLASH])
	var scope := _scope(game)
	var revision := game._v101.revision()
	var swapped := [SLASH, CRY]
	var expected := game._v101.selected_row()
	expected["skill_loadout"] = swapped
	var result := game.apply_skill_loadout(swapped, scope)
	assert_true(result.accepted, str(result))
	assert_eq([game._v101.revision(), game._v101.durable_revision()], [revision + 1, revision + 1])
	assert_eq(game._v101.selected_row(), expected, "only the ordered class slots change")
	game = _reopen()
	assert_eq(game._v101.selected_row(), expected)
	assert_eq(game.get_read_model()["skill_build"]["loadout"], swapped)
	if not _start(game):
		return
	var slots: Array = game.class_skill_status()["class_slots"]
	assert_eq(slots.map(func(row: Dictionary) -> String: return String(row["skill_id"])), swapped)
	assert_eq(game._v101.weapon_family(), &"sword")


func test_ordered_loadout_requires_rank_character_revision_and_menu() -> void:
	if not _guard():
		return
	var game := _open()
	_loadout_refused(game, [], _scope(game), SkillLoadoutTransaction.NOT_RANK_1)
	_close()
	_wipe()
	game = _build(40, {CRY: 1, SLASH: 1}, [CRY, SLASH])
	var good := _scope(game)
	var stale := {"character_id": good["character_id"], "profile_revision": good["profile_revision"] - 1}
	var other := {"character_id": "char_9", "profile_revision": good["profile_revision"]}
	_loadout_refused(game, [SLASH, CRY], stale, V101LoadoutTransaction.CODE_SCOPE)
	_loadout_refused(game, [SLASH, CRY], other, V101LoadoutTransaction.CODE_SCOPE)
	_loadout_refused(game, [CRY, CRY], good, SkillLoadoutRules.DUPLICATE_SKILL)
	if not _start(game):
		return
	_loadout_refused(game, [SLASH, CRY], _scope(game), V101ProfileItems.CODE_BOUNDARY)


func test_failed_ordered_loadout_keeps_both_save_files_and_retries_once() -> void:
	if not _guard():
		return
	var game := _build(40, {CRY: 1, SLASH: 1}, [CRY, SLASH])
	var scope := _scope(game)
	var before := _durable(game)
	var revision := game._v101.durable_revision()
	var store := game.profile_store
	store.fault_hook = func(at: String) -> bool: return at == "after_temp_verify"
	var failed := game.apply_skill_loadout([SLASH, CRY], scope)
	assert_false(failed.accepted, str(failed))
	assert_eq(_durable(game), before)
	assert_eq(game._v101.durable_revision(), revision)
	store.fault_hook = Callable()
	assert_true(game.apply_skill_loadout([SLASH, CRY], scope).accepted)
	assert_eq([game._v101.revision(), game._v101.durable_revision()], [int(scope["profile_revision"]) + 1, revision + 1])
	_loadout_refused(game, [SLASH, CRY], scope, V101LoadoutTransaction.CODE_SCOPE)
	assert_eq(_reopen()._v101.selected_row()["skill_loadout"], [SLASH, CRY])
