extends GutTest
## F05-T02: content parameters (D15-e fixture values) and controller factory validation.


func test_fixture_values_match_d15e() -> void:
	var params := WarriorControllerParams.fixture()
	assert_eq(params.patrol_radius, 220.0)
	assert_eq(params.leash_margin, 60.0)
	assert_eq(params.home_idle_radius, 10.0)
	assert_eq(params.leash_limit(), 280.0)
	assert_true(params.validate().is_valid())


func test_invalid_params_report_diagnostics() -> void:
	var params := WarriorControllerParams.new()
	params.patrol_radius = -1.0
	params.leash_margin = NAN
	var result: ValidationResult = params.validate()
	assert_true(result.has_issue(ValidationResult.CODE_NEGATIVE, "patrol_radius"))
	assert_true(result.has_issue(ValidationResult.CODE_NOT_FINITE, "leash_margin"))
	var big_home := WarriorControllerParams.new()
	big_home.home_idle_radius = 500.0
	assert_true(big_home.validate().has_issue(ValidationResult.CODE_OUT_OF_RANGE, "home_idle_radius"))


func test_factory_rejects_bad_input_with_diagnostics() -> void:
	var diag := ValidationResult.new()
	assert_null(WarriorController.create(ActorRef.none(), Vector2.ZERO, null, diag))
	assert_true(diag.has_issue(ValidationResult.CODE_NULL_VALUE, "actor"))
	var diag2 := ValidationResult.new()
	assert_null(WarriorController.create(ActorRef.create(1, 1), Vector2(5, 0), null, diag2))
	assert_true(diag2.has_issue(ValidationResult.CODE_OUT_OF_RANGE, "center"))
	var bad := WarriorControllerParams.new()
	bad.leash_margin = -5.0
	var diag3 := ValidationResult.new()
	assert_null(WarriorController.create(ActorRef.create(1, 1), Vector2.ZERO, bad, diag3))
	assert_true(diag3.has_issue(ValidationResult.CODE_NEGATIVE, "leash_margin"))


func test_controller_copies_params_and_actor() -> void:
	var params := WarriorControllerParams.new()
	var ref := ActorRef.create(1, 1)
	var controller: WarriorController = WarriorController.create(ref, Vector2.ZERO, params)
	assert_not_null(controller)
	params.patrol_radius = 5.0
	ref.actor_id = 9
	assert_eq(controller.actor().actor_id, 1, "controller does not alias the caller's ref")
	var rig := F05Rig.make(Vector2(100, 0))
	assert_not_null(rig.controller)
	rig.finish()
