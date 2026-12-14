extends GutTest
## F06 content boundary and controller construction (D15-f, D08, D12).


func test_fixture_content_matches_d15f_and_validates() -> void:
	var content: MageClassContent = MageClassContent.fixture()
	assert_eq(content.class_id, &"mage")
	assert_eq(content.center_tolerance, 30.0)
	assert_true(content.validate().is_valid())
	assert_eq(MageClassContent.FIXTURE_LABEL, &"fixture-v1-delegated-2026-12-13")


func test_invalid_content_is_reported_not_repaired() -> void:
	var content := MageClassContent.new()
	content.center_tolerance = -1.0
	var result: ValidationResult = content.validate()
	assert_true(result.has_issue(ValidationResult.CODE_NEGATIVE, "center_tolerance"))
	assert_eq(content.center_tolerance, -1.0, "no silent clamp")
	content.center_tolerance = NAN
	assert_true(content.validate().has_code(ValidationResult.CODE_NOT_FINITE))
	content.center_tolerance = 30.0
	content.class_id = &"warrior"
	assert_true(content.validate().has_issue(ValidationResult.CODE_UNKNOWN_CLASS, "class_id"))


func test_duplicate_does_not_alias() -> void:
	var content: MageClassContent = MageClassContent.fixture()
	var copy: MageClassContent = content.duplicate_content()
	copy.center_tolerance = 99.0
	assert_eq(content.center_tolerance, 30.0)


func test_create_validates_inputs() -> void:
	var diag := ValidationResult.new()
	assert_null(MageController.create(ActorRef.none(), Vector2.ZERO, null, diag))
	assert_true(diag.has_code(ValidationResult.CODE_NULL_VALUE))
	assert_null(MageController.create(null, Vector2.ZERO))
	var diag2 := ValidationResult.new()
	assert_null(MageController.create(ActorRef.create(1, 1), Vector2(INF, 0), null, diag2))
	assert_true(diag2.has_code(ValidationResult.CODE_NOT_FINITE))
	var bad := MageClassContent.new()
	bad.center_tolerance = -5.0
	assert_null(MageController.create(ActorRef.create(1, 1), Vector2.ZERO, bad))
	assert_not_null(MageController.create(ActorRef.create(1, 1), Vector2.ZERO))


func test_dead_or_missing_player_yields_empty_batch() -> void:
	var mage := ActorRef.create(1, 1)
	var controller: MageController = MageController.create(mage, Vector2.ZERO)
	var host := SimulationHost.new()
	var empty := SimulationSnapshot.new()
	var batch: IntentBatch = controller.produce(host.controller_query(), empty)
	assert_eq(batch.moves.size() + batch.attacks.size(), 0, "missing actor")
	var dead := CombatantSnapshot.new()
	dead.actor = ActorSnapshot.create(mage, &"mage", ActorSnapshot.NO_CHARACTER, Vector2(200, 0), 0, 180, 120.0)
	var snap := SimulationSnapshot.new()
	snap.actors.append(dead)
	batch = controller.produce(host.controller_query(), snap)
	assert_eq(batch.moves.size() + batch.attacks.size(), 0, "0 HP issues no intents even when displaced")
