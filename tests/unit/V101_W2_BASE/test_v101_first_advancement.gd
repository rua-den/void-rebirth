extends GutTest
## Pure contract fixtures; no application store, UI, gear graph, or actual
## authored Rank I curve/budget is introduced by these synthetic test tables.

const Rules = preload("res://game/domain/progression/attributes/v101_first_advancement.gd")
const HERO: StringName = &"char_1"
const CURRENT: int = 11
const CLASS_FAMILY := {
	&"warrior": &"sword", &"archer": &"slingshot", &"wizard": &"wand",
	&"brawler": &"gloves", &"assassin": &"dagger",
}


func _ledger(level: int = 30, rank: StringName = &"base") -> AttributeAllocation:
	var diag := ValidationResult.new()
	var earned := AttributeAllocation.earned_for(level, rank)
	var value := AttributeAllocation.restore(level, rank, earned,
		{&"str": 30, &"agi": 11, &"vit": 22, &"int": 9}, earned - 72, diag)
	assert_true(diag.is_valid(), diag.summary())
	assert_not_null(value)
	return value


func _hero(reserve: int = 10000, level: int = 30, cls: StringName = &"base",
		rank: StringName = &"base", exp: int = 0) -> V101FirstAdvancement.CharacterInput:
	var diag := ValidationResult.new()
	var input := Rules.capture_character(HERO, CURRENT, cls, rank,
		ProgressionRecord.create(level, exp), _ledger(level, rank), reserve, diag)
	assert_true(diag.is_valid(), diag.summary())
	assert_not_null(input)
	return input


func _world() -> Dictionary:
	return {"next_wave": 30, "conquest_complete": true, "area_unlocks": ["area_01", "area_02"]}


func _proof(character: StringName = HERO, revision: int = 7) -> V101FirstAdvancement.FoundationCompletion:
	var diag := ValidationResult.new()
	var proof := Rules.from_durable_world(character, revision, _world(), diag)
	assert_true(diag.is_valid(), diag.summary())
	assert_not_null(proof)
	return proof


func _table() -> LevelingTable:
	# Oracle only: Lv30 requires 3,000 x100, Lv31 3,100, and so on.
	return LevelingTable.create(&"synthetic-rank1-fixture", 80, 0, 100, 0, 0, {}, {})


func _policy(limit: int, table: LevelingTable = null) -> V101FirstAdvancement.ReservePolicy:
	var diag := ValidationResult.new()
	var rule := Rules.create_reserve_policy(_table() if table == null else table, Rules.X100_UNITS, limit, diag)
	assert_true(diag.is_valid(), diag.summary())
	assert_not_null(rule)
	return rule


func _stage(hero: V101FirstAdvancement.CharacterInput, proof: V101FirstAdvancement.FoundationCompletion,
		class_id: StringName, policy: V101FirstAdvancement.ReservePolicy) -> V101FirstAdvancement.Plan:
	var diag := ValidationResult.new()
	var plan := Rules.stage(hero, proof, class_id, policy, diag)
	assert_true(diag.is_valid(), diag.summary())
	assert_not_null(plan)
	return plan


func _verify_refunded(plan: V101FirstAdvancement.Plan, level: int, earned: int) -> void:
	assert_eq(plan.rank_id, &"rank_1")
	assert_eq(plan.progression().level, level)
	assert_eq(plan.refunded_points, 72)
	assert_eq(plan.allocation().earned(), earned)
	assert_eq(plan.allocation().unspent(), earned)
	assert_eq(plan.allocation().allocations(), {&"str": 0, &"agi": 0, &"vit": 0, &"int": 0})


func test_all_five_canonical_professions_refund_once_without_level_reset_or_default_release() -> void:
	for class_id: StringName in CLASS_FAMILY:
		var plan := _stage(_hero(), _proof(), class_id, null)
		assert_eq(plan.character_id, HERO)
		assert_eq(plan.expected_revision, CURRENT)
		assert_eq(plan.class_id, class_id)
		assert_eq(plan.career_family_id, CLASS_FAMILY[class_id])
		_verify_refunded(plan, 30, 145)
		assert_eq(plan.progression().exp_points, 0)
		assert_eq(plan.levels_from_reserve, 0)
		assert_eq(plan.reserve_released_x100, 0)
		assert_eq(plan.reserve_remaining_x100, 10000)


func test_staged_plan_and_authoritative_inputs_do_not_alias_one_another() -> void:
	var original_record := ProgressionRecord.create(30, 0)
	var original_ledger := _ledger()
	var durable := _world()
	var diag := ValidationResult.new()
	var hero := Rules.capture_character(HERO, CURRENT, &"base", &"base", original_record,
		original_ledger, 5000, diag)
	var proof := Rules.from_durable_world(HERO, 7, durable, diag)
	assert_true(diag.is_valid(), diag.summary())
	assert_not_null(hero)
	assert_not_null(proof)
	# Inputs are snapshots, not borrowed originals.
	original_record.level = 29
	assert_true(original_ledger.allocate(&"str", 1))
	durable["conquest_complete"] = false
	durable["area_unlocks"].pop_back()
	var plan := _stage(hero, proof, &"wizard", _policy(3000))
	_verify_refunded(plan, 31, 152)
	assert_eq(original_ledger.points(&"str"), 31)
	assert_eq(original_ledger.unspent(), 72)
	assert_eq(original_record.level, 29)
	# Returned copies cannot change the staged result.
	var exported_record := plan.progression()
	exported_record.level = 1
	var exported_allocation := plan.allocation()
	assert_true(exported_allocation.allocate(&"int", 10))
	_verify_refunded(plan, 31, 152)
	# Multiple plans from the same snapshot are only detached candidates.
	# They create no durable effect, and carry the same publication revision.
	var replay_preview := _stage(hero, proof, &"wizard", _policy(3000))
	assert_eq(replay_preview.progression().to_dict(), plan.progression().to_dict())
	assert_eq(replay_preview.expected_revision, CURRENT)
	assert_eq(replay_preview.reserve_remaining_x100, 2000)


func test_wave_arrival_boss_ko_on_defeat_or_unconfirmed_area_do_not_become_durable_completion() -> void:
	for mixed: Dictionary in [
			{"next_wave": 30, "conquest_complete": false, "area_unlocks": ["area_01"]},
			{"next_wave": 30, "conquest_complete": false, "area_unlocks": ["area_01", "area_02"]},
			{"next_wave": 30, "conquest_complete": true, "area_unlocks": ["area_01"]},
			{"next_wave": 30, "conquest_complete": true, "area_unlocks": ["area_01", "area_01"]},
			{"next_wave": 31, "conquest_complete": true, "area_unlocks": ["area_01", "area_02"]},
			{"next_wave": 30.0, "conquest_complete": true, "area_unlocks": ["area_01", "area_02"]},
			{"next_wave": 30, "conquest_complete": 1, "area_unlocks": ["area_01", "area_02"]},
			{"profile_id": "hollow_warden", "killed": true, "attempt_failed": true}]:
		var diag := ValidationResult.new()
		assert_null(Rules.from_durable_world(HERO, 7, mixed, diag), str(mixed))
		assert_true(diag.has_code(Rules.CODE_FOUNDATION))
	var diag := ValidationResult.new()
	assert_null(Rules.from_durable_world(HERO, 0, _world(), diag))
	assert_true(diag.has_code(Rules.CODE_FOUNDATION))
	# The frontier is shape-checked, not proof of a successful boss.
	# A later valid checkpoint can retain completion independent of its cursor.
	var later := _world()
	later["next_wave"] = 29
	diag = ValidationResult.new()
	assert_not_null(Rules.from_durable_world(HERO, 7, later, diag))
	assert_true(diag.is_valid(), diag.summary())


func test_first_selection_requires_matching_durable_owner_current_base_30_and_canonical_name() -> void:
	var hero := _hero()
	var proof := _proof()
	var no_proof: Array[V101FirstAdvancement.FoundationCompletion] = [null, _proof(&"char_2"), _proof(HERO, 12)]
	for invalid: V101FirstAdvancement.FoundationCompletion in no_proof:
		var diag := ValidationResult.new()
		assert_null(Rules.stage(hero, invalid, &"wizard", null, diag))
		assert_true(diag.has_code(Rules.CODE_FOUNDATION))
	for invalid: V101FirstAdvancement.CharacterInput in [_hero(1000, 29), _hero(1000, 30, &"base", &"base", 1),
			_hero(1000, 30, &"wizard", &"rank_1")]:
		var diag := ValidationResult.new()
		assert_null(Rules.stage(invalid, proof, &"wizard", null, diag))
		assert_true(diag.has_code(Rules.CODE_SCOPE))
	for invalid: StringName in [&"", &"base", &"mage", &"wand", &"Warrior", &"rank_2"]:
		var diag := ValidationResult.new()
		assert_null(Rules.stage(hero, proof, invalid, null, diag))
		assert_true(diag.has_code(Rules.CODE_PROFESSION))
	assert_eq(_stage(hero, proof, &"wizard", null).progression().level, 30)


func test_release_uses_only_explicit_allowance_and_grants_rank1_seven_points_per_legal_level() -> void:
	var proof := _proof()
	var plan := _stage(_hero(), proof, &"warrior", _policy(6107))
	_verify_refunded(plan, 32, 159)
	assert_eq(plan.progression().exp_points, 7)
	assert_eq(plan.levels_from_reserve, 2)
	assert_eq(plan.reserve_released_x100, 6107)
	assert_eq(plan.reserve_remaining_x100, 3893)
	var exact := _stage(_hero(3000), proof, &"warrior", _policy(9000))
	_verify_refunded(exact, 31, 152)
	assert_eq(exact.progression().exp_points, 0)
	assert_eq(exact.reserve_released_x100, 3000)
	assert_eq(exact.reserve_remaining_x100, 0)
	var deferred := _stage(_hero(), proof, &"brawler", _policy(0))
	_verify_refunded(deferred, 30, 145)
	assert_eq(deferred.reserve_released_x100, 0)
	assert_eq(deferred.reserve_remaining_x100, 10000)


func test_rank1_cap_keeps_unapplied_x100_reserve_without_unlocking_later_rank() -> void:
	var plan := _stage(_hero(Rules.EXACT_MAX), _proof(), &"assassin", _policy(Rules.EXACT_MAX))
	# Independent sum 100 * (30+79) * 50 / 2 = 272,500.
	_verify_refunded(plan, 80, 495)
	assert_eq(plan.progression().exp_points, 0)
	assert_eq(plan.levels_from_reserve, 50)
	assert_eq(plan.reserve_released_x100, 272500)
	assert_eq(plan.reserve_remaining_x100, Rules.EXACT_MAX - 272500)
	assert_eq(plan.reserve_released_x100 + plan.reserve_remaining_x100, Rules.EXACT_MAX)
	assert_eq(plan.rank_id, &"rank_1")
	var diag := ValidationResult.new()
	var already := Rules.capture_character(HERO, CURRENT + 1, plan.class_id, plan.rank_id,
		plan.progression(), plan.allocation(), plan.reserve_remaining_x100, diag)
	assert_true(diag.is_valid(), diag.summary())
	assert_null(Rules.stage(already, _proof(), &"archer", null, diag))
	assert_true(diag.has_code(Rules.CODE_SCOPE))


func test_rejects_unsafe_or_unvalidated_rank_tables_banks_and_units_before_any_release() -> void:
	for mode: String in ["missing", "cap", "linear", "quadratic", "constant", "non_monotonic",
			"enemy_key", "allowance", "max_allowance", "units"]:
		var rates := _table()
		var units := Rules.X100_UNITS
		var allowance := 4000
		match mode:
			"missing": rates = null
			"cap": rates.max_level = 79
			"linear": rates.threshold_linear = Rules.EXACT_MAX
			"quadratic": rates.threshold_quadratic = Rules.EXACT_MAX
			"constant": rates.threshold_constant = Rules.EXACT_MAX + 1
			"non_monotonic":
				rates.threshold_linear = 0
				rates.threshold_constant = 1
			"enemy_key": rates.base_exp = {2: 100}
			"allowance": allowance = -1
			"max_allowance": allowance = Rules.EXACT_MAX + 1
			"units": units = &"points"
		var diag := ValidationResult.new()
		assert_null(Rules.create_reserve_policy(rates, units, allowance, diag), mode)
		assert_false(diag.is_valid(), mode)
	for amount: int in [-1, Rules.EXACT_MAX + 1]:
		var diag := ValidationResult.new()
		assert_null(Rules.capture_character(HERO, CURRENT, &"base", &"base",
			ProgressionRecord.create(30, 0), _ledger(), amount, diag))
		assert_true(diag.has_code(Rules.CODE_SCOPE))
	var rates := _table()
	var bound := _policy(3000, rates)
	rates.max_level = 1
	rates.threshold_quadratic = Rules.EXACT_MAX
	var plan := _stage(_hero(), _proof(), &"archer", bound)
	_verify_refunded(plan, 31, 152)
	assert_eq(plan.reserve_released_x100, 3000)
