extends GutTest
## Synthetic rows exercise compiler contracts; nothing adds content to the live catalogs.

static func sample_node(id: StringName = &"fixture_rank_key") -> SkillNodeDef:
	return SkillNodeDef.active(id, &"warrior", &"sword", 1, &"sword", &"rage", 100, 120)


static func sample_row() -> Dictionary:
	return {"type": V101SkillCombatCatalog.ACTION, "delivery": ActionDef.INSTANT,
		"speed_channel": &"attack_speed", "channel": &"physical",
		"coefficient_bps": [10000, 11000, 12000, 13000, 14000],
		"shape": {"kind": ImpactShape.Kind.CIRCLE, "radius": 20},
		"center_source": true, "max_targets": 6, "impacts": [4], "end_tick": 20, "statuses": []}


static func chain_row() -> Dictionary:
	var row := sample_row()
	for key: String in ["shape", "center_source", "max_targets"]:
		row.erase(key)
	row.merge({"cast_range": 200, "chain": {"radius": 60, "falloff_bps": [5000, 2500]}})
	row.impacts = [4, 8, 12]
	return row


static func compile_row(row: Dictionary, rank: int = 1, family: StringName = &"sword") -> ClassSkillCompiler.Compiled:
	return ClassSkillCompiler.compile_definition(sample_node(), row, &"warrior", rank, family)


func _bad(row: Dictionary) -> void:
	var result := compile_row(row)
	assert_eq(result.reason, ClassSkillCompiler.INVALID_DEFINITION, str(row))
	assert_null(result.action)


func test_offsets_repeat_one_facing_shape_and_reject_over_eight_or_bad_types() -> void:
	var row := sample_row()
	row.offsets = [Vector2.ZERO, Vector2(50, 0)]
	var out := compile_row(row)
	assert_true(out.accepted)
	if out.accepted:
		assert_eq(out.action.area_shape.offsets, PackedVector2Array(row.offsets))
		assert_eq(out.action.range_units, 70.0)
		row.offsets[1] = Vector2.ONE
		assert_eq(out.action.area_shape.offsets, PackedVector2Array([Vector2.ZERO, Vector2(50, 0)]))
	for value: Variant in [[], [Vector2.ZERO, Vector2.INF], [Vector2(NAN, 0)], [1], 2, PackedVector2Array([Vector2.ZERO])]:
		row.offsets = value
		_bad(row)
	row.offsets = []
	row.offsets.resize(9)
	row.offsets.fill(Vector2.ZERO)
	_bad(row)


func test_final_statuses_apply_once_and_reject_single_hit_or_duplicate() -> void:
	var row := sample_row()
	var debuff := {"id": StatusDef.SLOW, "magnitude_bps": [100, 200, 300, 400, 500], "duration_ticks": 60}
	row.final_statuses = [debuff]
	_bad(row)
	row.impacts = [4, 8]
	var out := compile_row(row, 5)
	assert_true(out.accepted)
	if out.accepted:
		assert_eq(out.action.final_impact_statuses.size(), 1)
		if not out.action.final_impact_statuses.is_empty():
			assert_eq(out.action.final_impact_statuses[0].magnitude_bps, 500)
		assert_true(out.action.statuses.is_empty())
	row.final_statuses = [debuff, debuff]
	_bad(row)
	row.final_statuses = [debuff]
	row.statuses = [debuff]
	_bad(row)


func test_chain_coefficients_count_and_synergy_are_exact() -> void:
	var row := chain_row()
	for family: StringName in [&"sword", &"saber"]:
		for rank: int in range(1, 6):
			var out := compile_row(row, rank, family)
			assert_true(out.accepted, str(out.reason))
			if not out.accepted: continue
			var coefficient: int = row.coefficient_bps[rank - 1]
			if family == &"sword": coefficient = floori(coefficient * 1.15 + 0.001)
			assert_eq(out.action.coefficient_bps, coefficient)
			assert_eq(out.action.chain_coefficients, [floori(coefficient * 0.5), floori(coefficient * 0.25)] as Array[int])
			assert_null(out.action.area_shape)
			assert_eq(out.action.chain_radius, 60.0)
	for values: Variant in [[], [10000], [5000, 0], [5000, 10001], [5000.5, 1000], [1000, 2000, 3000]]:
		row.chain.falloff_bps = values
		_bad(row)


func test_blink_and_traverse_validate_legal_placement() -> void:
	var row := sample_row()
	row.merge({"blink_offset": 24, "blink_behind": true})
	_bad(row) # Cannot blink to caster-centered area.
	row.center_source = false
	row.cast_range = 150
	var out := compile_row(row)
	assert_true(out.accepted)
	if out.accepted:
		assert_eq(out.action.area_blink_offset, 24.0)
		assert_true(out.action.area_blink_behind)
		assert_true(out.action.area_locks_movement)
	row = sample_row()
	row.traverse_line = true
	_bad(row)
	row.shape = {"kind": ImpactShape.Kind.LINE, "range_units": 130, "width": 20}
	out = compile_row(row)
	assert_true(out.accepted)
	if out.accepted:
		assert_true(out.action.traverse_line)
		assert_true(out.action.area_locks_movement)
	row.impacts = [4, 8]
	_bad(row)


func test_auto_reserve_preserves_default_and_compiles_at_all_ranks() -> void:
	var row := sample_row()
	for enabled: bool in [false, true]:
		if enabled: row.auto_reserve = true
		for rank: int in range(1, 6):
			var out := compile_row(row, rank)
			assert_true(out.accepted)
			if out.accepted: assert_eq(out.action.auto_reserve, enabled)
	var node := sample_node()
	node.resource_cost = 0
	assert_false(ClassSkillCompiler.compile_definition(node, row, &"warrior", 1, &"sword").accepted)


func test_malformed_optional_keys_reject_without_exception() -> void:
	for patch: Dictionary in [{"auto_reserve": 1}, {"final_statuses": {}}, {"final_statuses": [null]},
			{"blink_behind": true}, {"blink_offset": "24"}, {"blink_offset": INF}, {"traverse_line": 1},
			{"chain": []}, {"chain": {"radius": NAN, "falloff_bps": [5000]}}]:
		var row := sample_row()
		row.merge(patch, true)
		_bad(row)
	for key: String in ["max_targets", "center_source", "shape", "follow_caster", "offsets", "zone", "blink_offset", "traverse_line"]:
		var row := chain_row()
		row[key] = sample_row().get(key, true)
		_bad(row)
	var passive := SkillNodeDef.passive(&"passive", &"warrior", &"sword", 2, &"sword")
	var p := {"type": V101SkillCombatCatalog.PASSIVE, "stats": [], "values": [1, 2, 3, 4, 5], "auto_reserve": true}
	assert_eq(ClassSkillCompiler.compile_definition(passive, p, &"warrior", 1, &"sword").reason, ClassSkillCompiler.INVALID_DEFINITION)
