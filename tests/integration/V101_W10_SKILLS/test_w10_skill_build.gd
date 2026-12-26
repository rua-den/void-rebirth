extends "res://tests/integration/V101_LOOP_WARRIOR/skill_case.gd"

const BLOODLUST := &"warrior_bloodlust"
const SLASH := &"warrior_rending_slash"
const SCATTER := &"archer_scatter_bolts"


func test_bloodlust_uses_the_row_two_gate_and_is_removed_by_menu_respec() -> void:
	if not _guard():
		return
	var game := _build(39, {String(SLASH): 3}, [])
	assert_eq(_command(game, &"learn", BLOODLUST).reason, SkillPointLedger.LEVEL_TOO_LOW)
	game = _edit(game, func(row: Dictionary) -> void:
		row["level"] = 40
		row["earned_attribute_points"] = AttributeAllocation.earned_for(40, AttributeAllocation.RANK_1)
		row["unspent_attribute_points"] = row["earned_attribute_points"]
		row["skill_points"] += 1
		row["wallet"]["gold"] = "3000")
	_ok(game, &"learn", BLOODLUST)
	var stale_scope := _scope(game)
	_ok(game, &"rank_up", BLOODLUST)
	var before := _durable(game)
	assert_eq(game.skill_command(&"rank_up", BLOODLUST, -1, stale_scope).reason,
		V101LoadoutTransaction.CODE_SCOPE)
	assert_eq(_durable(game), before)
	assert_eq(_command(game, &"set_slot", BLOODLUST, 0).reason, SkillLoadoutRules.NOT_ACTIVE)
	assert_eq(_durable(game), before)
	_ok(game, &"set_slot", SLASH, 0)
	game = _reopen()
	assert_eq(game._v101.selected_row()["skill_loadout"], [String(SLASH)])
	assert_eq(game._v101.selected_row()["skill_points"], 4)
	assert_eq(_bloodlust_value(game), [125])
	_ok(game, &"respec")
	game = _reopen()
	assert_eq(_bloodlust_value(game), [])
	assert_eq(game._v101.selected_row()["skill_points"], 10)
	assert_eq(game._v101.selected_row()["skill_loadout"], [])


func test_scatter_bolts_keeps_the_level_and_own_branch_sp_gate() -> void:
	if not _guard():
		return
	var game := _build(49, {"archer_heavy_bolt": 4}, [], &"archer")
	assert_eq(_command(game, &"learn", SCATTER).reason, SkillPointLedger.LEVEL_TOO_LOW)
	game = _edit(game, func(row: Dictionary) -> void:
		row["level"] = 50
		row["earned_attribute_points"] = AttributeAllocation.earned_for(50, AttributeAllocation.RANK_1)
		row["unspent_attribute_points"] = row["earned_attribute_points"]
		row["skill_points"] += 1
		row["learned_skills"] = {"archer_heavy_bolt": 3, "archer_volley": 2})
	assert_eq(_command(game, &"learn", SCATTER).reason, SkillPointLedger.BRANCH_SP_TOO_LOW)
	_ok(game, &"rank_up", &"archer_heavy_bolt")
	_ok(game, &"learn", SCATTER)
	_ok(game, &"set_slot", &"archer_volley", 0)
	_ok(game, &"set_slot", SCATTER, 1)
	game = _reopen()
	if not _start(game):
		return
	assert_eq(game.get_read_model()["class_slots"].map(
		func(row: Dictionary) -> StringName: return row["skill_id"]), [&"archer_volley", SCATTER])


func _bloodlust_value(game: MvpGame) -> Array:
	var row := game._v101.selected_row()
	var diag := ValidationResult.new()
	var tree := V101SkillCatalog.for_class(&"warrior")
	var conditions := SkillLoadoutTransaction.passive_conditions(tree, row["learned_skills"], diag)
	assert_true(diag.is_valid(), diag.summary())
	return conditions.map(func(effect: ConditionalSkillEffect) -> int: return effect.value_bps)
