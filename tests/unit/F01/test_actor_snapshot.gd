extends GutTest
## Synthetic fixtures only: numbers are validation examples, not balance or approved targets.


class FixtureDefinition:
	extends RefCounted
	var definition_id: StringName = &"fixture_def"
	var max_hp: float = 20.0
	var speed: float = 2.5


func _snapshot_from(def: FixtureDefinition, actor_id: int) -> ActorSnapshot:
	return ActorSnapshot.create(
		ActorRef.create(0, actor_id),
		def.definition_id,
		&"",
		Vector2(1.0, -2.0),
		def.max_hp,
		def.max_hp,
		def.speed
	)


func _valid() -> ActorSnapshot:
	return _snapshot_from(FixtureDefinition.new(), 1)


func test_explicit_finite_values_accepted() -> void:
	var snapshot: ActorSnapshot = _valid()
	assert_true(snapshot.validate().is_valid(), snapshot.validate().summary())
	assert_false(snapshot.has_character(), "Empty sentinel means no character.")
	var edge: ActorSnapshot = ActorSnapshot.create(
		ActorRef.create(3, 9), &"d", &"fixture_char_a", Vector2.ZERO, 0.0, 5.0, 0.0
	)
	assert_true(edge.validate().is_valid(), "HP 0 and speed 0 are within bounds.")
	edge.hp = 5.0
	assert_true(edge.validate().is_valid(), "HP == max_hp is within bounds.")


func test_invalid_values_rejected_not_repaired() -> void:
	var cases: Array[Dictionary] = [
		{"field": "max_hp", "value": 0.0, "code": ValidationResult.CODE_NOT_POSITIVE},
		{"field": "max_hp", "value": -1.0, "code": ValidationResult.CODE_NOT_POSITIVE},
		{"field": "max_hp", "value": NAN, "code": ValidationResult.CODE_NOT_FINITE},
		{"field": "max_hp", "value": INF, "code": ValidationResult.CODE_NOT_FINITE},
		{"field": "hp", "value": -0.5, "code": ValidationResult.CODE_OUT_OF_RANGE},
		{"field": "hp", "value": 20.5, "code": ValidationResult.CODE_OUT_OF_RANGE},
		{"field": "hp", "value": NAN, "code": ValidationResult.CODE_NOT_FINITE},
		{"field": "hp", "value": -INF, "code": ValidationResult.CODE_NOT_FINITE},
		{
			"field": "move_speed_units_per_second",
			"value": -0.1,
			"code": ValidationResult.CODE_NEGATIVE
		},
		{
			"field": "move_speed_units_per_second",
			"value": INF,
			"code": ValidationResult.CODE_NOT_FINITE
		},
	]
	for case: Dictionary in cases:
		var snapshot: ActorSnapshot = _valid()
		snapshot.set(case["field"], case["value"])
		var result: ValidationResult = snapshot.validate()
		assert_true(
			result.has_issue(case["code"], case["field"]),
			"%s=%s expects %s" % [case["field"], case["value"], case["code"]]
		)
		assert_eq(result.issues[0].source_id, "actor:0/1", "Diagnostic names the source.")
	var hp_case: ActorSnapshot = _valid()
	hp_case.hp = 99.0
	hp_case.validate()
	assert_eq(hp_case.hp, 99.0, "Validation never clamps the stored value.")


func test_invalid_position_ids_and_actor_rejected() -> void:
	var snapshot: ActorSnapshot = _valid()
	snapshot.position = Vector2(NAN, 0.0)
	assert_true(snapshot.validate().has_issue(ValidationResult.CODE_NOT_FINITE, "position"), "NaN position.")
	snapshot = _valid()
	snapshot.position = Vector2(INF, 0.0)
	assert_true(snapshot.validate().has_issue(ValidationResult.CODE_NOT_FINITE, "position"), "Inf position.")
	snapshot = _valid()
	snapshot.definition_id = &""
	assert_true(snapshot.validate().has_issue(ValidationResult.CODE_EMPTY_ID, "definition_id"), "Empty definition.")
	snapshot = _valid()
	snapshot.actor = ActorRef.create(0, 0)
	assert_true(snapshot.validate().has_issue(ValidationResult.CODE_NOT_POSITIVE, "actor.actor_id"), "Zero actor.")
	snapshot = _valid()
	snapshot.actor = ActorRef.create(-1, 1)
	assert_true(snapshot.validate().has_issue(ValidationResult.CODE_NEGATIVE, "actor.generation"), "Negative gen.")


func test_two_snapshots_from_one_definition_are_independent() -> void:
	var def := FixtureDefinition.new()
	var first: ActorSnapshot = _snapshot_from(def, 1)
	var second: ActorSnapshot = _snapshot_from(def, 2)
	first.hp = 4.0
	first.position = Vector2(9.0, 9.0)
	first.actor.actor_id = 50
	assert_eq(second.hp, 20.0, "Second HP unchanged.")
	assert_eq(second.position, Vector2(1.0, -2.0), "Second position unchanged.")
	assert_eq(second.actor.actor_id, 2, "Second actor ref unchanged.")
	assert_eq(def.max_hp, 20.0, "Definition unchanged.")


func test_copy_is_independent_of_source_and_other_snapshots() -> void:
	var source: ActorSnapshot = _valid()
	var other: ActorSnapshot = _snapshot_from(FixtureDefinition.new(), 2)
	var copy: ActorSnapshot = source.duplicate_snapshot()
	assert_true(copy.equals(source), "Copy equals source at creation.")
	assert_ne(copy.actor, source.actor, "ActorRef is not aliased.")
	copy.hp = 1.0
	copy.max_hp = 30.0
	copy.position = Vector2(5.0, 5.0)
	copy.actor.generation = 4
	copy.character_id = &"fixture_char_a"
	assert_eq(source.hp, 20.0, "Source hp unchanged.")
	assert_eq(source.max_hp, 20.0, "Source max_hp unchanged.")
	assert_eq(source.position, Vector2(1.0, -2.0), "Source position unchanged.")
	assert_eq(source.actor.generation, 0, "Source actor generation unchanged.")
	assert_false(source.has_character(), "Source character unchanged.")
	assert_eq(other.hp, 20.0, "Other snapshot unchanged.")
	assert_false(copy.equals(source), "Copy diverged.")


func test_factory_does_not_alias_input_actor_ref() -> void:
	var ref: ActorRef = ActorRef.create(0, 5)
	var snapshot: ActorSnapshot = ActorSnapshot.create(ref, &"d", &"", Vector2.ZERO, 1.0, 1.0, 0.0)
	ref.actor_id = 99
	assert_eq(snapshot.actor.actor_id, 5, "Snapshot keeps its own reference copy.")
