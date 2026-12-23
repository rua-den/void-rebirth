extends GutTest
## Boss composition records over shared primitives, and repeated impact shapes.


func test_repeated_circles_are_a_union_with_inclusive_edges() -> void:
	var shape := ImpactShape.circle(Vector2(100, 0), 40.0).repeated(PackedVector2Array([Vector2.ZERO, Vector2(0, 60)]))
	shape.facing = Vector2.RIGHT
	for inside: Vector2 in [Vector2(100, 0), Vector2(60, 0), Vector2(100, 100), Vector2(100, 30)]:
		assert_true(shape.contains(inside), str(inside))
	for outside: Vector2 in [Vector2(59, 0), Vector2(100, 101), Vector2(100, -41)]:
		assert_false(shape.contains(outside), str(outside))
	# The offsets turn with the facing.
	shape.facing = Vector2.DOWN
	assert_true(shape.contains(Vector2(40, 0)))
	assert_false(shape.contains(Vector2(100, 100)))
	var row := {"actor": ActorRef.create(1, 2), "position": Vector2(100, 0), "team": 1, "alive": true}
	assert_eq(shape.select_targets([row], 0, 8).size(), 1, "overlap still hits once")
	assert_eq(shape.duplicate_shape().offsets, shape.offsets)
	assert_null(ImpactShape.circle(Vector2.ZERO, 1.0).repeated(PackedVector2Array([Vector2(INF, 0)])))


func test_every_boss_binds_valid_actions_with_boss_telegraphs() -> void:
	for id: StringName in [&"mire_matron", &"quarry_colossus"]:
		var spawn := AreaBossContent.spawn(id, Vector2.ZERO, 1)
		assert_true(spawn.validate().is_valid())
		var actions := {}
		for action: ActionDef in spawn.action_definitions:
			assert_true(action.validate().is_valid(), action.validate().summary())
			actions[action.action_id] = action
			if action.category != ActionDef.NORMAL:
				assert_true(action.area_boss)
				assert_gte(action.windup_ticks, TelegraphedImpact.MIN_BOSS_WARNING_TICKS)
		var last := 10001
		for phase: Dictionary in AreaBossContent.record(id)["phases"]:
			assert_true(actions.has(phase["ability"]))
			assert_lt(phase["enter_hp_bps"], last)
			last = phase["enter_hp_bps"]
	assert_null(AreaBossContent.spawn(&"hollow_warden", Vector2.ZERO, 1))
	assert_true(AreaCatalog.is_boss_id(&"mire_matron"))


func test_zone_binding_flag_requires_a_zone() -> void:
	var action := AreaBossContent.spawn(&"quarry_colossus", Vector2.ZERO, 1).action_definitions[1]
	action.area_zone_ends_with_source = true
	assert_false(action.validate().is_valid())
