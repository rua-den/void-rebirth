extends GutTest
## F12-T02: D10 thresholds, overflow, cap, entitlement, wave scaling, validation.

var table: LevelingTable = ExpFixtureData.table()
const C: StringName = &"warrior_1"


func _kill(rec: ProgressionRecord, ledger: ExpLedger, attempt: int, spawn: StringName, enemy: StringName, wave: int) -> ExpAwardResult:
	return LevelingService.award_kill(rec, ledger, table, C, attempt, spawn, enemy, wave)


func test_fixture_table_valid() -> void:
	assert_true(table.validate().is_valid(), table.validate().summary())


func test_thresholds_exact() -> void:
	assert_eq(table.exp_to_next(1), 24)
	assert_eq(table.exp_to_next(10), 195)
	assert_eq(table.exp_to_next(19), 528)
	assert_eq(table.exp_to_next(29), 1088)
	assert_eq(table.exp_to_next(30), -1, "cap level has no threshold")
	assert_eq(table.exp_to_next(0), -1)


func test_below_at_above_threshold() -> void:
	var rec: ProgressionRecord = ProgressionRecord.new_character()
	var r: ExpAwardResult = LevelingService.apply_exp(rec, table, 23)
	assert_true(r.accepted)
	assert_eq([rec.level, rec.exp_points], [1, 23])
	assert_eq(r.levels_gained, 0)
	r = LevelingService.apply_exp(rec, table, 1)
	assert_eq([rec.level, rec.exp_points], [2, 0], "exactly at threshold levels once")
	assert_eq(r.levels_gained, 1)
	r = LevelingService.apply_exp(rec, table, table.exp_to_next(2) + 5)
	assert_eq([rec.level, rec.exp_points], [3, 5], "overflow carries")


func test_multi_level_award() -> void:
	var rec: ProgressionRecord = ProgressionRecord.new_character()
	# L1 24 + L2 35 + L3 48 = 107; +10 carries into L4.
	var r: ExpAwardResult = LevelingService.apply_exp(rec, table, 117)
	assert_eq([rec.level, rec.exp_points], [4, 10])
	assert_eq([r.old_level, r.new_level, r.levels_gained], [1, 4, 3])
	assert_eq(r.discarded, 0)


func test_reach_cap_holds_zero_and_discards() -> void:
	var rec: ProgressionRecord = ProgressionRecord.create(29, 1000)
	var r: ExpAwardResult = LevelingService.apply_exp(rec, table, 88 + 500)
	assert_eq([rec.level, rec.exp_points], [30, 0])
	assert_eq(r.discarded, 500)
	assert_eq(r.applied, 88)
	r = LevelingService.apply_exp(rec, table, 9999)
	assert_true(r.accepted)
	assert_eq([rec.level, rec.exp_points, r.discarded, r.levels_gained], [30, 0, 9999, 0])


func test_huge_award_is_bounded() -> void:
	var rec: ProgressionRecord = ProgressionRecord.new_character()
	var r: ExpAwardResult = LevelingService.apply_exp(rec, table, 4611686018427387904)
	assert_eq([rec.level, rec.exp_points], [30, 0])
	assert_true(r.discarded > 0)


func test_negative_amount_and_invalid_record_rejected() -> void:
	var rec: ProgressionRecord = ProgressionRecord.new_character()
	var r: ExpAwardResult = LevelingService.apply_exp(rec, table, -1)
	assert_false(r.accepted)
	assert_true(r.diagnostics.has_code(ValidationResult.CODE_NEGATIVE))
	var bad: ProgressionRecord = ProgressionRecord.create(1, 24)
	r = LevelingService.apply_exp(bad, table, 5)
	assert_false(r.accepted)
	assert_eq(bad.exp_points, 24, "unchanged")
	bad = ProgressionRecord.create(31, 0)
	assert_false(LevelingService.apply_exp(bad, table, 5).accepted)
	bad = ProgressionRecord.create(30, 3)
	assert_false(LevelingService.apply_exp(bad, table, 5).accepted)


func test_wave_scaling_floor_examples() -> void:
	var d := ValidationResult.new()
	assert_eq(LevelingService.exp_for_kill(table, &"grunt", 1, d), 6)
	assert_eq(LevelingService.exp_for_kill(table, &"grunt", 10, d), 8, "6*136/100=8.16")
	assert_eq(LevelingService.exp_for_kill(table, &"grunt", 29, d), 12, "6*212/100=12.72")
	assert_eq(LevelingService.exp_for_kill(table, &"swarmer", 1, d), 3)
	assert_eq(LevelingService.exp_for_kill(table, &"swarmer", 10, d), 4, "3*136/100=4.08")
	assert_eq(LevelingService.exp_for_kill(table, &"swarmer", 29, d), 6, "3*212/100=6.36")
	assert_eq(LevelingService.exp_for_kill(table, &"brute", 1, d), 20)
	assert_eq(LevelingService.exp_for_kill(table, &"brute", 10, d), 27, "20*136/100=27.2")
	assert_eq(LevelingService.exp_for_kill(table, &"brute", 20, d), 35, "20*176/100=35.2")
	assert_eq(LevelingService.exp_for_kill(table, &"brute", 29, d), 42, "20*212/100=42.4")
	assert_true(d.is_valid())


func test_boss_exp_fixed_regardless_of_wave() -> void:
	var d := ValidationResult.new()
	assert_eq(LevelingService.exp_for_kill(table, &"hollow_warden", 30, d), 500)
	assert_eq(LevelingService.exp_for_kill(table, &"hollow_warden", 1, d), 500)


func test_unknown_enemy_and_bad_wave_rejected() -> void:
	var d := ValidationResult.new()
	assert_eq(LevelingService.exp_for_kill(table, &"slime", 1, d), -1)
	assert_true(d.has_code(LevelingTable.CODE_UNKNOWN_ENEMY))
	d = ValidationResult.new()
	assert_eq(LevelingService.exp_for_kill(table, &"grunt", 0, d), -1)
	assert_true(d.has_code(ValidationResult.CODE_OUT_OF_RANGE))
	var rec: ProgressionRecord = ProgressionRecord.new_character()
	var ledger := ExpLedger.new()
	assert_false(_kill(rec, ledger, 1, &"w1c0s0", &"slime", 1).accepted)
	assert_eq(ledger.size(), 0, "rejected input does not consume the key")


func test_duplicate_key_awards_once() -> void:
	var rec: ProgressionRecord = ProgressionRecord.new_character()
	var ledger := ExpLedger.new()
	var first: ExpAwardResult = _kill(rec, ledger, 1, &"w1c0s0", &"grunt", 1)
	assert_eq([first.accepted, first.duplicate, first.amount], [true, false, 6])
	var dup: ExpAwardResult = _kill(rec, ledger, 1, &"w1c0s0", &"grunt", 1)
	assert_true(dup.accepted)
	assert_true(dup.duplicate)
	assert_eq(dup.amount, 0)
	assert_eq(rec.exp_points, 6)


func test_new_attempt_and_distinct_spawn_award_again() -> void:
	var rec: ProgressionRecord = ProgressionRecord.new_character()
	var ledger := ExpLedger.new()
	_kill(rec, ledger, 1, &"w1c0s0", &"grunt", 1)
	_kill(rec, ledger, 2, &"w1c0s0", &"grunt", 1)
	_kill(rec, ledger, 2, &"w1c0s1", &"grunt", 1)
	assert_eq(rec.exp_points, 18)
	assert_eq(ledger.size(), 3)
	var other := ExpLedger.new()
	assert_true(LevelingService.award_kill(rec, other, table, &"mage_1", 1, &"w1c0s0", &"grunt", 1).amount > 0)


func test_ledger_key_scoped_by_character() -> void:
	var ledger := ExpLedger.new()
	assert_true(ledger.try_grant(&"a", 1, &"s"))
	assert_true(ledger.try_grant(&"b", 1, &"s"))
	assert_false(ledger.try_grant(&"a", 1, &"s"))
	assert_true(ledger.has(&"a", 1, &"s"))


func test_hud_read_model() -> void:
	var hud: LevelHudModel = LevelHudModel.from_record(ProgressionRecord.create(1, 12), table)
	assert_eq([hud.level, hud.exp_points, hud.exp_to_next, hud.progress_pct, hud.at_max_level], [1, 12, 24, 50, false])
	hud = LevelHudModel.from_record(ProgressionRecord.create(30, 0), table)
	assert_eq([hud.exp_to_next, hud.progress_pct, hud.at_max_level], [0, 100, true])


func test_invalid_table_data_diagnosed() -> void:
	var zero: LevelingTable = LevelingTable.create(&"t", 5, 0, 0, 0, 4, {}, {})
	assert_true(zero.validate().has_code(LevelingTable.CODE_BAD_THRESHOLD))
	var neg: LevelingTable = LevelingTable.create(&"t", 5, 5, -1, 0, 4, {}, {})
	assert_true(neg.validate().has_code(ValidationResult.CODE_NEGATIVE))
	var flat: LevelingTable = LevelingTable.create(&"t", 5, 5, 0, 0, 4, {}, {})
	assert_true(flat.validate().has_code(LevelingTable.CODE_BAD_THRESHOLD), "non-increasing")
	var bad_max: LevelingTable = LevelingTable.create(&"t", 0, 5, 1, 0, 4, {}, {})
	assert_true(bad_max.validate().has_code(ValidationResult.CODE_OUT_OF_RANGE))
	var both: LevelingTable = LevelingTable.create(&"t", 5, 5, 1, 0, 4, {&"x": 1}, {&"x": 2})
	assert_true(both.validate().has_code(ValidationResult.CODE_DUPLICATE_ID))


func test_record_dict_roundtrip_and_rejects() -> void:
	var rec: ProgressionRecord = ProgressionRecord.create(5, 7)
	var d := ValidationResult.new()
	var back: ProgressionRecord = ProgressionRecord.from_dict(rec.to_dict(), table, d)
	assert_true(d.is_valid())
	assert_eq([back.level, back.exp_points], [5, 7])
	assert_ne(back, rec)
	var bad := ValidationResult.new()
	assert_null(ProgressionRecord.from_dict({"level": 5}, table, bad))
	assert_false(bad.is_valid())
	bad = ValidationResult.new()
	assert_null(ProgressionRecord.from_dict({"level": 1, "exp": 99999}, table, bad))
	assert_false(bad.is_valid())
	bad = ValidationResult.new()
	assert_null(ProgressionRecord.from_dict({"level": 1.5, "exp": 0}, table, bad))
	assert_false(bad.is_valid())
