extends GutTest
## Synthetic fixtures only. 1/60 s is a fixture duration, not a selected tick rate.

const FIXTURE_DELTA: float = 1.0 / 60.0


func _header(sequence: int, actor_id: int = 1, kind: IntentHeader.Kind = IntentHeader.Kind.MOVE) -> IntentHeader:
	return IntentHeader.create(sequence, ActorRef.create(0, actor_id), kind)


func _envelope(delta: float, headers: Array[IntentHeader]) -> StepEnvelope:
	return StepEnvelope.create(0, 0, delta, headers)


func test_valid_envelope_accepted_and_order_preserved() -> void:
	var headers: Array[IntentHeader] = [
		_header(0, 3, IntentHeader.Kind.CAST),
		_header(2, 1, IntentHeader.Kind.ATTACK),
		_header(10, 2, IntentHeader.Kind.MOVE),
	]
	var envelope: StepEnvelope = _envelope(FIXTURE_DELTA, headers)
	assert_true(envelope.validate().is_valid(), envelope.validate().summary())
	assert_eq(envelope.intents.size(), 3, "All headers kept.")
	assert_eq(envelope.intents[0].actor.actor_id, 3, "Order preserved (actor not prioritized).")
	assert_eq(envelope.intents[1].sequence, 2, "Order preserved.")
	assert_eq(envelope.intents[2].sequence, 10, "Order preserved.")
	assert_true(_envelope(FIXTURE_DELTA, [] as Array[IntentHeader]).validate().is_valid(), "Empty list is valid.")


func test_header_target_optional_sentinel_and_valid_target() -> void:
	var no_target: IntentHeader = _header(0)
	assert_true(no_target.target.is_none(), "Default target is the none sentinel.")
	assert_true(no_target.validate("s", "h").is_valid(), "No target is valid.")
	var targeted: IntentHeader = IntentHeader.create(1, ActorRef.create(0, 1), IntentHeader.Kind.ATTACK, ActorRef.create(0, 2))
	assert_true(targeted.validate("s", "h").is_valid(), "Valid target accepted.")
	var bad: IntentHeader = IntentHeader.create(1, ActorRef.create(0, 1), IntentHeader.Kind.ATTACK, ActorRef.create(-1, 2))
	assert_true(bad.validate("s", "h").has_issue(ValidationResult.CODE_NEGATIVE, "h.target.generation"), "Bad target.")


func test_invalid_duration_rejected() -> void:
	var cases: Array[float] = [NAN, INF, -INF, 0.0, -0.0, -FIXTURE_DELTA]
	for delta: float in cases:
		var result: ValidationResult = _envelope(delta, [] as Array[IntentHeader]).validate()
		assert_false(result.is_valid(), "Duration %s must be rejected." % delta)
		assert_true(
			result.has_issue(ValidationResult.CODE_NOT_FINITE, "delta_seconds")
			or result.has_issue(ValidationResult.CODE_NOT_POSITIVE, "delta_seconds"),
			"Duration diagnostic carries code and field path for %s." % delta
		)
	var envelope: StepEnvelope = _envelope(-1.0, [] as Array[IntentHeader])
	envelope.validate()
	assert_eq(envelope.delta_seconds, -1.0, "Validation never repairs the value.")
	assert_eq(_envelope(NAN, [] as Array[IntentHeader]).validate().issues[0].source_id, "step:0", "Source id.")


func test_negative_indices_rejected() -> void:
	var envelope: StepEnvelope = StepEnvelope.create(-1, -2, FIXTURE_DELTA, [] as Array[IntentHeader])
	var result: ValidationResult = envelope.validate()
	assert_true(result.has_issue(ValidationResult.CODE_NEGATIVE, "step_index"), "Negative step index.")
	assert_true(result.has_issue(ValidationResult.CODE_NEGATIVE, "generation"), "Negative generation.")
	var neg_seq: StepEnvelope = _envelope(FIXTURE_DELTA, [_header(-1)] as Array[IntentHeader])
	assert_true(neg_seq.validate().has_issue(ValidationResult.CODE_NEGATIVE, "intents[0].sequence"), "Negative sequence.")


func test_duplicate_sequence_rejected() -> void:
	var envelope: StepEnvelope = _envelope(FIXTURE_DELTA, [_header(1), _header(1, 2)] as Array[IntentHeader])
	var result: ValidationResult = envelope.validate()
	assert_true(result.has_issue(ValidationResult.CODE_DUPLICATE_SEQUENCE, "intents[1].sequence"), "Duplicate.")
	assert_eq(envelope.intents[0].sequence, 1, "Not sorted or dropped.")
	assert_eq(envelope.intents.size(), 2, "Not dropped.")


func test_out_of_order_sequence_rejected_not_sorted() -> void:
	var envelope: StepEnvelope = _envelope(FIXTURE_DELTA, [_header(5), _header(2, 2), _header(7, 3)] as Array[IntentHeader])
	var result: ValidationResult = envelope.validate()
	assert_true(result.has_issue(ValidationResult.CODE_OUT_OF_ORDER_SEQUENCE, "intents[1].sequence"), "Out of order.")
	assert_eq(result.issues.size(), 1, "Only the offending header is reported.")
	assert_eq(envelope.intents[0].sequence, 5, "Order untouched.")
	assert_eq(envelope.intents[1].sequence, 2, "Order untouched.")


func test_invalid_header_actor_reported_with_path() -> void:
	var bad: IntentHeader = IntentHeader.create(0, ActorRef.create(0, 0), IntentHeader.Kind.MOVE)
	var result: ValidationResult = _envelope(FIXTURE_DELTA, [bad] as Array[IntentHeader]).validate()
	assert_true(result.has_issue(ValidationResult.CODE_NOT_POSITIVE, "intents[0].actor.actor_id"), "Actor path.")
	var unknown_kind: IntentHeader = _header(0)
	unknown_kind.kind = 99 as IntentHeader.Kind
	assert_true(unknown_kind.validate("s", "h").has_issue(ValidationResult.CODE_UNKNOWN_KIND, "h.kind"), "Unknown kind.")


func test_envelope_construction_and_copy_do_not_alias() -> void:
	var headers: Array[IntentHeader] = [_header(0), _header(1, 2)]
	var envelope: StepEnvelope = _envelope(FIXTURE_DELTA, headers)
	headers[0].sequence = 40
	headers.clear()
	assert_eq(envelope.intents[0].sequence, 0, "Input list mutation does not leak in.")
	var copy: StepEnvelope = envelope.duplicate_envelope()
	assert_true(copy.equals(envelope), "Copy equals source.")
	copy.intents[1].sequence = 9
	copy.delta_seconds = 1.0
	assert_eq(envelope.intents[1].sequence, 1, "Source header unchanged.")
	assert_eq(envelope.delta_seconds, FIXTURE_DELTA, "Source duration unchanged.")
	assert_false(copy.equals(envelope), "Copy diverged.")


## Pure fixture pipeline: seeded generation of envelopes, validation, copy and an order label.
func _run_fixture(seed_value: int) -> PackedStringArray:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var out: PackedStringArray = PackedStringArray()
	var sequence: int = 0
	for step: int in 5:
		var headers: Array[IntentHeader] = []
		for _i: int in rng.randi_range(0, 4):
			sequence += rng.randi_range(1, 3)
			var kind: IntentHeader.Kind = rng.randi_range(0, 2) as IntentHeader.Kind
			headers.append(_header(sequence, rng.randi_range(1, 4), kind))
		var envelope: StepEnvelope = StepEnvelope.create(step, 0, FIXTURE_DELTA, headers)
		var copy: StepEnvelope = envelope.duplicate_envelope()
		var labels: PackedStringArray = PackedStringArray()
		for header: IntentHeader in copy.intents:
			labels.append("%d:%d:%d" % [header.sequence, header.actor.actor_id, int(header.kind)])
		out.append("%d|%s|%s" % [step, str(copy.validate().is_valid()), ",".join(labels)])
	return out


func test_same_seed_same_inputs_reproduce_same_output() -> void:
	var first: PackedStringArray = _run_fixture(12345)
	var second: PackedStringArray = _run_fixture(12345)
	assert_eq(first, second, "Same seed and inputs give identical output.")
	for line: String in first:
		assert_true(line.contains("|true|"), "Generated fixture envelopes are valid: " + line)
	assert_ne(_run_fixture(12345), _run_fixture(999), "A different seed explores different output.")
