extends "res://tests/unit/V101_LOOP_WARRIOR/warrior_case.gd"


func _placement_row() -> Dictionary:
	var row := V101SkillCombatCatalog.definition(&"warrior_rending_slash")
	row["shape"] = {"kind": ImpactShape.Kind.CIRCLE, "radius": 20.0}
	row["center_source"] = false
	row["cast_range"] = 80.0
	row["statuses"] = []
	return row


func _compiled(row: Dictionary, family: StringName = &"saber") -> ClassSkillCompiler.Compiled:
	var branch := &"berserker" if family == &"saber" else &"earthbreaker"
	var node := SkillNodeDef.active(&"fixture_target_area", &"warrior", branch, 1, family,
		&"rage", 1500, 90)
	return ClassSkillCompiler.compile_definition(node, row, &"warrior", 1, family)


func test_target_circle_hits_a_foe_outside_the_caster_circle(
		family: StringName = use_parameters([&"hammer", &"saber"])) -> void:
	var out := _compiled(_placement_row(), family)
	assert_true(out.accepted, out.reason)
	assert_not_null(out.action)
	if out.action == null:
		return
	assert_false(out.action.area_center_source)
	assert_eq(out.action.range_units, 80.0)
	_open(out.action)
	assert_eq(_cast(out.action), [[14, 264 if family == &"saber" else 240]])


func test_a_target_zone_pulses_with_its_synergy_and_status(
		family: StringName = use_parameters([&"hammer", &"saber"])) -> void:
	var row := _placement_row()
	row["coefficient_bps"] = [2500, 2500, 2500, 2500, 2500]
	row["zone"] = {"duration": 120, "interval": 40, "coefficient_bps": row["coefficient_bps"],
		"statuses": [{"id": StatusDef.SLOW, "magnitude_bps": 3000, "duration_ticks": 60}]}
	var out := _compiled(row, family)
	assert_true(out.accepted, out.reason)
	assert_not_null(out.action)
	if out.action == null:
		return
	assert_eq(out.action.area_zone_coefficient_bps, 2875)
	_open(out.action)
	# Only the initial contact can use the full-HP bonus, never the zone pulses.
	assert_eq(_cast(out.action), [[14, 39 if family == &"saber" else 35]])
	var pulses: Array[int] = []
	var status_seen := false
	for step: int in 121:
		for event: SimEvent in host.step().events:
			if event.type == SimEvent.ATTACK_HIT and event.action_def_id == out.action.action_id:
				pulses.append(event.amount)
		status_seen = status_seen or host.actor_statuses(foe).has(StatusDef.SLOW)
	assert_eq(pulses, [35, 35, 35])
	assert_true(status_seen)


func test_invalid_placement_and_zone_data_are_rejected() -> void:
	for change: Array in [["cast_range", 0], ["cast_range", "80"], ["follow_caster", true],
			["zone", {}], ["zone", {"duration": 90, "interval": 0,
				"coefficient_bps": [2500, 2500, 2500, 2500, 2500], "statuses": []}]]:
		var row := _placement_row()
		row[change[0]] = change[1]
		assert_eq(_compiled(row).reason, ClassSkillCompiler.INVALID_DEFINITION, str(change))


func test_every_ranged_or_assassin_skill_compiles_at_every_rank() -> void:
	var expected: Dictionary = {&"wizard": 9, &"archer": 9, &"assassin": 9}
	for profession: StringName in expected:
		var count := 0
		for id: StringName in V101SkillCombatCatalog.DEFINITIONS:
			var node := V101SkillCatalog.find(id)
			if node.class_id != profession:
				continue
			count += 1
			for rank: int in range(1, node.max_rank + 1):
				var compiled := ClassSkillCompiler.compile(profession, id, rank, node.synergy_family_id)
				assert_true(compiled.accepted, "%s %d: %s" % [id, rank, compiled.reason])
		assert_eq(count, expected[profession])


func test_speed_passives_add_basis_points_and_duelist_move_speed_stays_fixed() -> void:
	var expected: Array = [
		[&"wizard", &"wizard_studious", StatRegistry.CAST_SPEED, 400, 800],
		[&"archer", &"archer_quick_draw", StatRegistry.ATTACK_SPEED, 400, 800],
		[&"archer", &"archer_reload_drills", StatRegistry.COOLDOWN_REDUCTION, 400, 800],
		[&"assassin", &"assassin_duelists_pace", StatRegistry.ATTACK_SPEED, 300, 700],
	]
	for entry: Array in expected:
		for rank: int in [1, 5]:
			var compiled := ClassSkillCompiler.compile(entry[0], entry[1], rank, &"")
			assert_true(compiled.accepted, compiled.reason)
			if not compiled.accepted:
				continue
			var row := compiled.rows[0]
			assert_eq([row.stat_id, row.modifier_kind, row.value],
				[entry[2], StatRegistry.FLAT, entry[3] if rank == 1 else entry[4]])
			if entry[0] == &"assassin":
				var fixed := compiled.rows[1]
				assert_eq([fixed.stat_id, fixed.modifier_kind, fixed.value],
					[StatRegistry.MOVE_SPEED, StatRegistry.FLAT, 5])


func test_volley_and_flurry_scale_at_late_ranks() -> void:
	var volley := ClassSkillCompiler.compile(&"archer", &"archer_volley", 1, &"slingshot").action
	var volley_mastered := ClassSkillCompiler.compile(&"archer", &"archer_volley", 5, &"slingshot").action
	assert_eq([volley.range_units, volley.area_shape.width, volley.resource_cost], [330.0, 66.0, 1800])
	assert_eq(volley.coefficient_bps, 8050)
	assert_eq(volley_mastered.coefficient_bps, 12650)
	var flurry := ClassSkillCompiler.compile(&"assassin", &"assassin_crescent_flurry", 1, &"dagger").action
	var flurry_mastered := ClassSkillCompiler.compile(&"assassin", &"assassin_crescent_flurry", 5, &"dagger").action
	assert_eq(flurry.cooldown_ticks, 360)
	assert_eq(flurry.coefficient_bps, 10000)
	assert_eq(flurry_mastered.coefficient_bps, 24000)
