extends "res://tests/unit/V101_LOOP_WARRIOR/warrior_case.gd"
## R02: a new skill made of the existing mechanics is a tree node and a data row only.


func _node(kind: StringName) -> SkillNodeDef:
	if kind == SkillNodeDef.PASSIVE:
		return SkillNodeDef.passive(&"fixture_variant", &"warrior", &"vanguard", 2, &"sword")
	return SkillNodeDef.active(&"fixture_variant", &"warrior", &"berserker", 1, &"saber",
		&"rage", 1500, 90)


func _variant_row() -> Dictionary:
	var row := V101SkillCombatCatalog.definition(&"warrior_rending_slash")
	row["coefficient_bps"] = [5000, 6000, 7000, 8000, 9000]
	row["shape"] = {"kind": ImpactShape.Kind.RING, "inner_radius": 20.0, "radius": 75.0}
	row["impacts"] = [6, 12]
	row["end_tick"] = 20
	row["statuses"] = [{"id": StatusDef.SLOW, "magnitude_bps": [1000, 1100, 1200, 1300, 1400],
		"duration_ticks": 60}]
	return row


func _compile(node: SkillNodeDef, row: Dictionary, rank: int = 2) -> ClassSkillCompiler.Compiled:
	return ClassSkillCompiler.compile_definition(node, row, &"warrior", rank, &"sword")


func test_a_data_only_active_compiles_and_runs() -> void:
	var out := _compile(_node(SkillNodeDef.ACTIVE), _variant_row())
	assert_true(out.accepted, out.reason)
	var def := out.action
	assert_eq([def.action_id, def.coefficient_bps, def.resource_cost, def.cooldown_ticks,
		def.range_units, def.statuses[0].magnitude_bps],
		[&"fixture_variant", 6000, 1500, 90, 75.0, 1100])
	_open(def)
	# 132 x 60% = 79, minus PDEF 2.
	assert_eq(_cast(def), [[6, 77], [12, 77]])
	assert_eq(host.actor_statuses(foe).keys(), [StatusDef.SLOW])


func test_a_data_only_passive_compiles() -> void:
	var row := {"type": V101SkillCombatCatalog.PASSIVE, "values": [100, 200, 300, 400, 500],
		"stats": [[StatRegistry.MAX_HP, StatRegistry.PERCENT_BPS]]}
	var out := _compile(_node(SkillNodeDef.PASSIVE), row, 5)
	assert_true(out.accepted, out.reason)
	assert_eq(_warrior_stats(31, out.rows).max_hp, 466 * 10500 / 10000)


func test_malformed_rows_are_rejected_whole() -> void:
	var cases: Array[Dictionary] = []
	for change: Array in [["coefficient_bps", [1, 2]], ["coefficient_bps", [0, 0, 0, 0, 0]],
			["impacts", []], ["impacts", [6, 30]], ["max_targets", 0], ["channel", &"fire"],
			["shape", {"kind": ImpactShape.Kind.CIRCLE, "radius": 0.0}], ["type", &"other"],
			["statuses", [{"id": StatusDef.SLOW, "magnitude_bps": [1], "duration_ticks": 60}]],
			["statuses", [{"id": StatusDef.STUN, "magnitude_bps": 0, "duration_ticks": 31}]]]:
		var row := _variant_row()
		row[change[0]] = change[1]
		cases.append(row)
	for row: Dictionary in cases:
		var out := _compile(_node(SkillNodeDef.ACTIVE), row)
		assert_eq(out.reason, ClassSkillCompiler.INVALID_DEFINITION, str(row))
		assert_null(out.action)
	# A row whose type does not fit the tree node.
	assert_eq(_compile(_node(SkillNodeDef.PASSIVE), _variant_row()).reason,
		ClassSkillCompiler.INVALID_DEFINITION)
	var passive := V101SkillCombatCatalog.definition(&"warrior_iron_skin")
	assert_eq(_compile(_node(SkillNodeDef.ACTIVE), passive).reason, ClassSkillCompiler.INVALID_DEFINITION)
	passive["values"] = [1]
	assert_eq(_compile(_node(SkillNodeDef.PASSIVE), passive, 1).reason, ClassSkillCompiler.INVALID_DEFINITION)


func test_a_missing_key_or_a_fraction_is_invalid_not_a_script_error() -> void:
	var active := _variant_row()
	for key: String in active:
		var row := active.duplicate(true)
		row.erase(key)
		_assert_invalid(SkillNodeDef.ACTIVE, row)
	for part: String in ["shape", "statuses"]:
		var source: Dictionary = active["shape"] if part == "shape" else active["statuses"][0]
		for key: String in source:
			var row := active.duplicate(true)
			(row["shape"] if part == "shape" else row["statuses"][0]).erase(key)
			_assert_invalid(SkillNodeDef.ACTIVE, row)
	for change: Array in [["coefficient_bps", [5000, 6000.5, 7000, 8000, 9000]], ["impacts", [6.0, 12]],
			["end_tick", 20.5], ["max_targets", 6.5], ["center_source", 1],
			["statuses", [{"id": StatusDef.SLOW, "magnitude_bps": 10.5, "duration_ticks": 60}]],
			["statuses", [{"id": StatusDef.SLOW, "magnitude_bps": 10, "duration_ticks": 60.5}]]]:
		var row := active.duplicate(true)
		row[change[0]] = change[1]
		_assert_invalid(SkillNodeDef.ACTIVE, row)
	var passive := V101SkillCombatCatalog.definition(&"warrior_iron_skin")
	for key: String in passive:
		var row := passive.duplicate(true)
		row.erase(key)
		_assert_invalid(SkillNodeDef.PASSIVE, row)
	for change: Array in [["values", [1, 2, 3.5, 4, 5]], ["values", 1], ["stats", [[StatRegistry.MAX_HP]]]]:
		var row := passive.duplicate(true)
		row[change[0]] = change[1]
		_assert_invalid(SkillNodeDef.PASSIVE, row)


## No area skill is placed away from its caster yet.
func test_a_target_centred_area_is_invalid() -> void:
	var row := _variant_row()
	row["center_source"] = false
	_assert_invalid(SkillNodeDef.ACTIVE, row)


func _assert_invalid(kind: StringName, row: Dictionary) -> void:
	var out := _compile(_node(kind), row)
	assert_eq(out.reason, ClassSkillCompiler.INVALID_DEFINITION, str(row))
	assert_null(out.action)
	assert_eq(out.rows.size(), 0)
