extends GutTest
## F12-T04: level payoff through F02's StatCalculator/ActorCombatState (D15-h, D15-i, D11-b 5(c)).

const NONE: Array[StatContribution] = []
var table: LevelingTable = ExpFixtureData.table()


func _player(level: int) -> ActorCombatState:
	var d := ValidationResult.new()
	var s: ActorCombatState = ActorCombatState.create(
		ActorRef.create(1, 1), FixtureStatTables.profile(&"warrior"), level, NONE, d
	)
	assert_true(d.is_valid(), d.summary())
	return s


func _stats(level: int) -> StatBlock:
	return StatCalculator.calculate(FixtureStatTables.profile(&"warrior"), level, NONE, ValidationResult.new())


func test_warrior_l1_to_l5_payoff_via_calculator() -> void:
	assert_eq(_stats(1).max_hp, 220)
	assert_eq(_stats(5).max_hp, 300)
	assert_eq(_stats(1).attack, 18)
	assert_eq(_stats(5).attack, 30)


func test_level_up_reconciles_hp_without_full_heal() -> void:
	var rec: ProgressionRecord = ProgressionRecord.new_character()
	var state: ActorCombatState = _player(1)
	state.apply_damage(DamageRequest.create(ActorRef.create(1, 9), state.actor(), 102))  # 100 dmg -> 120
	# 24+35+48+63 = 170 EXP -> level 5
	var award: ExpAwardResult = LevelingService.apply_exp(rec, table, 170)
	assert_eq([rec.level, rec.exp_points, award.levels_gained], [5, 0, 4])
	assert_eq(state.level(), 1, "combat state untouched until phase 5(c)")
	var change: StatChangeResult = LevelingService.reconcile_stats(rec, state, NONE)
	assert_true(change.accepted)
	assert_eq([change.old_max_hp, change.new_max_hp], [220, 300])
	assert_eq(state.max_hp(), 300)
	assert_eq(state.hp(), 200, "120 + 80 delta, missing 100 unchanged")
	assert_eq(state.final_stats().attack, 30)


func test_reconcile_is_idempotent_and_noop_without_level_change() -> void:
	var rec: ProgressionRecord = ProgressionRecord.new_character()
	var state: ActorCombatState = _player(1)
	assert_null(LevelingService.reconcile_stats(rec, state, NONE))
	LevelingService.apply_exp(rec, table, 24)
	assert_true(LevelingService.reconcile_stats(rec, state, NONE).accepted)
	assert_null(LevelingService.reconcile_stats(rec, state, NONE), "second call is a no-op")
	assert_eq(state.max_hp(), 240)


func test_level_up_keeps_equipment_contributions() -> void:
	var rec: ProgressionRecord = ProgressionRecord.new_character()
	var hide: Array[StatContribution] = [
		StatContribution.create(&"patched_hide", StatBlock.create(30, 0, 1), StatBlock.new())
	]
	var d := ValidationResult.new()
	var state: ActorCombatState = ActorCombatState.create(
		ActorRef.create(1, 1), FixtureStatTables.profile(&"warrior"), 1, hide, d
	)
	LevelingService.apply_exp(rec, table, 24)
	LevelingService.reconcile_stats(rec, state, hide)
	assert_eq(state.max_hp(), 270, "(220 + 20 + 30)")


func test_same_tick_death_keeps_level_on_record_not_combat_state() -> void:
	var rec: ProgressionRecord = ProgressionRecord.new_character()
	var state: ActorCombatState = _player(1)
	state.apply_damage(DamageRequest.create(ActorRef.create(1, 9), state.actor(), 100000))
	assert_eq(state.hp(), 0)
	var deaths: Array[DeathEvent] = ActorCombatState.resolve_deaths([state] as Array[ActorCombatState], 5, 1)
	assert_eq(deaths.size(), 1)
	# D03/D15-i: rewards for same-tick kills are still granted after the player's death.
	var award: ExpAwardResult = LevelingService.apply_exp(rec, table, 24)
	assert_eq(rec.level, 2, "earned level kept on the record")
	assert_eq(award.levels_gained, 1)
	var change: StatChangeResult = LevelingService.reconcile_stats(rec, state, NONE)
	assert_false(change.accepted)
	assert_true(change.diagnostics.has_code(ActorCombatState.CODE_ACTOR_DEAD))
	assert_eq([state.level(), state.hp(), state.max_hp()], [1, 0, 220], "no heal or revival")
	# Next attempt builds a fresh state at the record's level with full HP.
	var d := ValidationResult.new()
	var fresh: ActorCombatState = ActorCombatState.create(
		ActorRef.create(2, 1), FixtureStatTables.profile(&"warrior"), rec.level, NONE, d
	)
	assert_eq([fresh.level(), fresh.hp(), fresh.max_hp()], [2, 240, 240])


func test_exp_for_kill_independent_of_inventory_path() -> void:
	# F12 never sees inventory: a rejected loot for the same kill cannot change EXP (D10/D16).
	var rec: ProgressionRecord = ProgressionRecord.new_character()
	var ledger := ExpLedger.new()
	var r: ExpAwardResult = LevelingService.award_kill(rec, ledger, table, &"w", 1, &"w1c0s0", &"brute", 1)
	assert_eq([r.amount, rec.exp_points, rec.level], [20, 20, 1])
