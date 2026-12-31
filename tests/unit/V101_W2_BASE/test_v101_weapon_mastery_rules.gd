extends GutTest
## Exact x100 rules. Authority enters via a trusted accepted EXP result and
## existing claim receipt, never by installing a second gameplay ledger.

const Rules = preload("res://game/domain/progression/mastery/v101_weapon_mastery_rules.gd")
const HERO: StringName = &"char_1"
const ATTEMPT: int = 41
const BASE: StringName = AttributeAllocation.BASE
const RANK_1: StringName = AttributeAllocation.RANK_1


func _scope(level: int = 5, rank: StringName = BASE, career: StringName = &"",
		attempt: int = ATTEMPT, character: StringName = HERO) -> Rules.Scope:
	return Rules.Scope.create(character, attempt, rank, level, career)


func _claim(spawn_id: StringName = &"w1c0s0", attempt: int = ATTEMPT,
		character: StringName = HERO) -> RewardEntitlementKey:
	return RewardEntitlementKey.create(character, attempt, spawn_id)


func _award(amount: int, applied: int = -1) -> ExpAwardResult:
	var award := ExpAwardResult.new()
	award.accepted = true
	award.amount = amount
	award.applied = amount if applied == -1 else applied
	award.discarded = amount - award.applied
	return award


func _credit(scope: Rules.Scope, banks: Dictionary, family: StringName, award: ExpAwardResult,
		diag: ValidationResult, already_paid: bool = false) -> Rules.CreditPlan:
	return Rules.plan_credit(scope, banks, Rules.AwardSource.KILL, _claim(), family, award, already_paid, diag)


func test_exact_cumulative_x100_thresholds_and_every_supported_boundary() -> void:
	var anchors := {0: 0, 1: 10000, 2: 13000, 3: 17000, 5: 28000, 8: 52000, 30: 503000, 80: 3328000}
	for level: int in anchors:
		assert_eq(Rules.threshold_x100(level), anchors[level], "L%d" % level)
	assert_eq(Rules.threshold_x100(-1), -1)
	assert_eq(Rules.threshold_x100(81), -1)
	assert_eq(Rules.threshold_x100(9007199254740991), -1)
	assert_eq(Rules.effective_level(9999, 30, BASE), 0)
	assert_eq(Rules.effective_level(10000, 1, BASE), 1)
	# Independent finite-difference oracle: first increment +30 XP, then
	# each next increment grows by +10 XP. No quadratic expression here.
	var next := 10000
	var delta := 3000
	for n: int in range(1, 81):
		assert_eq(Rules.threshold_x100(n), next, "finite difference L%d" % n)
		assert_eq(Rules.effective_level(next - 1, 80, RANK_1), n - 1)
		assert_eq(Rules.effective_level(next, 80, RANK_1), n)
		next += delta
		delta += 1000


func test_rank_cap_projects_a_level_without_truncating_any_raw_bank() -> void:
	for n: int in [1, 4, 5, 7, 8, 26, 30]:
		assert_eq(Rules.effective_level(Rules.MAX_XP_X100, n, BASE), n)
	for n: int in [30, 31, 65, 79, 80]:
		assert_eq(Rules.effective_level(Rules.MAX_XP_X100, n, RANK_1), n)
	assert_eq(Rules.effective_level(52000, 7, BASE), 7)
	assert_eq(Rules.effective_level(52000, 8, BASE), 8)
	assert_eq(Rules.effective_level(52000, 29, RANK_1), -1)
	assert_eq(Rules.effective_level(52000, 31, BASE), -1)
	assert_eq(Rules.effective_level(52000, 0, BASE), -1)
	assert_eq(Rules.effective_level(-1, 5, BASE), -1)
	assert_eq(Rules.effective_level(Rules.MAX_XP_X100 + 1, 80, RANK_1), -1)
	assert_eq(Rules.effective_level(52000, 79, &"rank_2"), -1) # V101-D89: Rank II starts at 80.


func test_frozen_base_kill_credits_only_matching_origin_not_other_wieldable_lines() -> void:
	var original := {"sword": 9999, "wand": 52000, "slingshot": 17, "gloves": 0, "dagger": 8}
	var before := original.duplicate(true)
	var diag := ValidationResult.new()
	for family: StringName in V101ItemTemplate.TRIAL_FAMILIES:
		var credit := _credit(_scope(), original, family, _award(150), diag)
		assert_true(diag.is_valid(), diag.summary())
		assert_not_null(credit)
		if credit != null:
			assert_eq(credit.status, Rules.CreditStatus.CREDITED)
			assert_eq(credit.family_id, family)
			assert_eq(credit.claim_key, "char_1|41|w1c0s0")
			assert_eq(credit.bank_before_x100, original.get(family))
			assert_eq(credit.bank_after_x100, original.get(family) + 150)
			assert_eq(credit.credit_x100, 150)
		assert_eq(original, before, "A plan never mutates a bank or another family.")
	var no_origin := _credit(_scope(), original, &"", _award(400), diag)
	assert_eq(no_origin.status, Rules.CreditStatus.NO_ORIGIN)
	assert_eq(no_origin.family_id, &"")
	assert_eq(no_origin.credit_x100, 0)
	var free := _credit(_scope(), original, &"sword", _award(0), diag)
	assert_eq(free.status, Rules.CreditStatus.ZERO)
	assert_eq(free.credit_x100, 0)


func test_actual_exp_and_mastery_pay_once_for_the_same_accepted_entitlement() -> void:
	var table := ExpFixtureData.w1_table()
	var record := ProgressionRecord.create(5, 88)
	var ledger := ExpLedger.new()
	var original := {&"slingshot": 9999, &"sword": 25000}
	var award := LevelingService.award_kill(record, ledger, table, HERO, ATTEMPT, &"w1c0s0", &"brute", 1)
	var diag := ValidationResult.new()
	var plan := _credit(_scope(), original, &"slingshot", award, diag)
	assert_true(diag.is_valid(), diag.summary())
	assert_eq(award.amount, 150)
	assert_eq(record.exp_points, 238)
	assert_eq(plan.credit_x100, 150)
	assert_eq(plan.bank_after_x100, 10149)
	assert_eq(original[&"sword"], 25000)
	# Fixture-only transaction owner: publish the plan's single line and record
	# the existing entitlement. The policy never maintains another ledger.
	var settled := original.duplicate(true)
	settled[plan.family_id] = plan.bank_after_x100
	var duplicate := LevelingService.award_kill(record, ledger, table, HERO, ATTEMPT, &"w1c0s0", &"brute", 1)
	assert_true(duplicate.duplicate)
	assert_eq(ledger.size(), 1)
	assert_eq(record.exp_points, 238)
	assert_eq(_credit(_scope(), settled, &"slingshot", duplicate, diag).status, Rules.CreditStatus.DUPLICATE)
	var delayed_receipt := _credit(_scope(), settled, &"slingshot", award, diag, true)
	assert_eq(delayed_receipt.status, Rules.CreditStatus.DUPLICATE)
	assert_eq(delayed_receipt.credit_x100, 0)
	assert_eq(settled[&"slingshot"], 10149)
	assert_true(diag.is_valid(), diag.summary())


func test_applied_plus_reserve_credit_once_and_reserve_release_does_not_train() -> void:
	var table := ExpFixtureData.w1_table()
	var record := ProgressionRecord.create(29, table.exp_to_next(29) - 75)
	var award := LevelingService.apply_exp(record, table, 400)
	assert_eq(award.new_level, 30)
	assert_eq(award.applied, 75)
	assert_eq(award.discarded, 325)
	var old := Rules.threshold_x100(31) - 10
	var banks := {"wand": old, "sword": 88}
	var diag := ValidationResult.new()
	var plan := _credit(_scope(30), banks, &"wand", award, diag)
	assert_true(diag.is_valid(), diag.summary())
	assert_eq(plan.credit_x100, 400, "Original amount already includes the reserve portion exactly once.")
	assert_eq(plan.bank_after_x100, old + 400)
	assert_eq(banks["wand"], old)
	assert_eq(Rules.effective_level(plan.bank_after_x100, 30, BASE), 30)
	assert_eq(Rules.effective_level(plan.bank_after_x100, 31, RANK_1), 31)
	var settled := {"wand": plan.bank_after_x100, "sword": 88}
	var rank_one := _scope(31, RANK_1, &"wand")
	# Apply a distinct valid raw EXP result after promotion, not a new kill.
	var release := Rules.plan_credit(rank_one, settled, Rules.AwardSource.RESERVE_RELEASE, null,
		&"wand", _award(325), false, diag)
	assert_eq(release.status, Rules.CreditStatus.RESERVE_RELEASE)
	assert_eq(release.family_id, &"")
	assert_eq(release.credit_x100, 0)
	assert_eq(settled["wand"], old + 400)
	assert_eq(settled["sword"], 88)
	assert_true(diag.is_valid(), diag.summary())


func test_profession_credit_only_uses_committed_career_and_preserves_older_lines() -> void:
	var banks := {"sword": 102000, "wand": 28000, "dagger": 52000, "rod": 50000}
	var before := banks.duplicate(true)
	var promoted := _scope(30, RANK_1, &"wand")
	var diag := ValidationResult.new()
	for blocked: StringName in [&"sword", &"dagger", &"bow"]:
		var plan := _credit(promoted, banks, blocked, _award(1000), diag)
		assert_eq(plan.status, Rules.CreditStatus.FROZEN)
		assert_eq(plan.credit_x100, 0)
		assert_eq(banks, before)
	for family: StringName in [&"wand", &"rod", &"spellbook"]:
		var ready := _credit(promoted, banks, family, _award(1000), diag)
		assert_true(diag.is_valid(), diag.summary())
		assert_eq(ready.status, Rules.CreditStatus.CREDITED)
		assert_eq(ready.family_id, family)
		assert_eq(ready.bank_after_x100, int(before.get(family, 0)) + 1000)
		assert_eq(banks, before)
	for broken_scope: Rules.Scope in [_scope(25, RANK_1, &"wand"), _scope(30, RANK_1, &""),
			_scope(5, BASE, &"wand"), _scope(31, RANK_1, &"nonexistent")]:
		var refused := ValidationResult.new()
		assert_null(_credit(broken_scope, banks, &"wand", _award(5), refused))
		assert_true(refused.has_code(Rules.CODE_BAD_SCOPE))


func test_wrong_character_attempt_invalid_receipt_and_numeric_inputs_fail_closed() -> void:
	var current := {"sword": 500}
	for claim: RewardEntitlementKey in [null, _claim(&"w1c0s0", 42), _claim(&"w1c0s0", ATTEMPT, &"char_2"),
			_claim(&"corrupted|id"), _claim(&"")]:
		var diag := ValidationResult.new()
		assert_null(Rules.plan_credit(_scope(), current, Rules.AwardSource.KILL, claim,
			&"sword", _award(150), false, diag))
		assert_true(diag.has_code(Rules.CODE_BAD_AWARD))
	var unbalanced := _award(150)
	unbalanced.discarded = 1
	var rejected := _award(10)
	rejected.accepted = false
	var unverified := _award(10)
	unverified.diagnostics.add(ValidationResult.CODE_OUT_OF_RANGE, "fixture", "xp", "Rejected upstream.")
	for award: ExpAwardResult in [null, unbalanced, rejected, unverified, _award(-5), _award(Rules.MAX_XP_X100 + 1)]:
		var diag := ValidationResult.new()
		assert_null(_credit(_scope(), current, &"sword", award, diag))
		assert_true(diag.has_code(Rules.CODE_BAD_AWARD))
	for malformed: Dictionary in [{"sword": 1.0}, {"sword": -1}, {"sword": true},
			{42: 1}, {"sword": Rules.MAX_XP_X100 + 1}, {"bow": 3}, {"sword": 500, "new_authored": 55}]:
		var diag := ValidationResult.new()
		assert_null(_credit(_scope(), malformed, &"sword", _award(150), diag))
		assert_true(diag.has_code(Rules.CODE_BAD_BANK))
	var unspecified := ValidationResult.new()
	assert_null(Rules.plan_credit(_scope(), current, Rules.AwardSource.UNAVAILABLE, _claim(),
		&"sword", _award(150), false, unspecified))
	assert_true(unspecified.has_code(Rules.CODE_BAD_AWARD))
	var diag := ValidationResult.new()
	assert_null(_credit(_scope(), current, &"unknown", _award(150), diag))
	assert_true(diag.has_code(Rules.CODE_BAD_AWARD))
	assert_eq(current, {"sword": 500})


func test_checked_bank_addition_preserves_exact_limit_without_integer_wrap_or_saturation() -> void:
	var almost := {&"gloves": Rules.MAX_XP_X100 - 1}
	var scope := _scope(80, RANK_1, &"gloves")
	var diag := ValidationResult.new()
	var accepted := _credit(scope, almost, &"gloves", _award(1), diag)
	assert_true(diag.is_valid(), diag.summary())
	assert_eq(accepted.bank_after_x100, Rules.MAX_XP_X100)
	var rejected := ValidationResult.new()
	assert_null(_credit(scope, almost, &"gloves", _award(2), rejected))
	assert_true(rejected.has_code(Rules.CODE_CAPACITY))
	assert_eq(almost[&"gloves"], Rules.MAX_XP_X100 - 1)
	var full := {&"gloves": Rules.MAX_XP_X100}
	rejected = ValidationResult.new()
	assert_null(_credit(scope, full, &"gloves", _award(Rules.MAX_XP_X100), rejected))
	assert_true(rejected.has_code(Rules.CODE_CAPACITY))
	assert_eq(full[&"gloves"], Rules.MAX_XP_X100)


func test_equipped_milestones_use_the_current_matching_capped_bank_only() -> void:
	var diag := ValidationResult.new()
	var banks := {"sword": 52000, "wand": 27999, "dagger": 52000, "slingshot": 0}
	var sword := Rules.equipped_passives(_scope(8), banks, &"sword", diag)
	assert_eq(sword.family_id, &"sword")
	assert_eq(sword.effective_level, 8)
	assert_eq(sword.physical_atk_bonus_bps, 1000)
	assert_eq(sword.magic_atk_bonus_bps, 1000)
	assert_true(sword.normal_splash_unlocked)
	var rank_capped := Rules.equipped_passives(_scope(4), banks, &"sword", diag)
	assert_eq(rank_capped.effective_level, 4)
	assert_eq(rank_capped.physical_atk_bonus_bps, 0)
	assert_eq(rank_capped.magic_atk_bonus_bps, 0)
	assert_false(rank_capped.normal_splash_unlocked)
	var wand := Rules.equipped_passives(_scope(8), banks, &"wand", diag)
	assert_eq(wand.family_id, &"wand")
	assert_eq(wand.effective_level, 4)
	assert_eq(wand.magic_atk_bonus_bps, 0)
	banks["wand"] = 28000
	wand = Rules.equipped_passives(_scope(8), banks, &"wand", diag)
	assert_eq(wand.effective_level, 5)
	assert_eq(wand.magic_atk_bonus_bps, 1000)
	assert_eq(wand.physical_atk_bonus_bps, 1000)
	assert_false(wand.normal_splash_unlocked)
	var empty := Rules.equipped_passives(_scope(8, BASE, &"", 0), banks, &"", diag)
	assert_eq(empty.family_id, &"")
	assert_eq(empty.effective_level, 0)
	assert_false(empty.normal_splash_unlocked)
	var archived := Rules.equipped_passives(_scope(30, RANK_1, &"wand"), banks, &"dagger", diag)
	assert_eq(archived.effective_level, 0)
	assert_eq(archived.physical_atk_bonus_bps, 0)
	assert_false(archived.normal_splash_unlocked)
	assert_true(diag.is_valid(), diag.summary())


func test_splash_policy_uses_start_snapshot_normal_same_family_and_is_nonrecursive() -> void:
	assert_eq(Rules.SPLASH_PRE_DEF_BPS, 8000)
	assert_eq(Rules.SPLASH_RADIUS_WORLD_UNITS, 48.0)
	assert_true(Rules.normal_splash_eligible(&"dagger", 8, &"dagger", ActionDef.NORMAL, false))
	assert_true(Rules.normal_splash_eligible(&"sword", 80, &"sword", ActionDef.NORMAL, false))
	assert_false(Rules.normal_splash_eligible(&"dagger", 7, &"dagger", ActionDef.NORMAL, false))
	assert_false(Rules.normal_splash_eligible(&"dagger", 8, &"wand", ActionDef.NORMAL, false))
	assert_false(Rules.normal_splash_eligible(&"dagger", 8, &"", ActionDef.NORMAL, false))
	assert_false(Rules.normal_splash_eligible(&"dagger", 8, &"dagger", ActionDef.WEAPON_ACTIVE, false))
	assert_false(Rules.normal_splash_eligible(&"dagger", 8, &"dagger", ActionDef.NORMAL, true))
	assert_false(Rules.normal_splash_eligible(&"dagger", 81, &"dagger", ActionDef.NORMAL, false))
	assert_false(Rules.normal_splash_eligible(&"", 8, &"", ActionDef.NORMAL, false))


func test_stamped_mastery_never_qualifies_area_normal_or_zone_pulses() -> void:
	var area := ActionDef.new()
	area.category = ActionDef.NORMAL
	area.origin_family_id = &"sword"
	area.area_shape = ImpactShape.circle(Vector2.ZERO, 20.0)
	var stamp := W2MasteryCombatStamp.create(&"sword", 8)
	var ordinary := ActionDef.new()
	ordinary.category = ActionDef.NORMAL
	ordinary.origin_family_id = &"sword"
	assert_true(stamp.qualifies_for(ordinary))
	assert_false(stamp.qualifies_for(area))
