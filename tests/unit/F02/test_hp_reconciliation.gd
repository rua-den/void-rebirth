extends GutTest
## F02-AC04: single stat/HP authority; D15-h max-HP reconciliation applied once.

const NO_CONTRIBUTIONS: Array[StatContribution] = []


func _warrior(level: int = 1) -> ActorCombatState:
	var diag := ValidationResult.new()
	var state: ActorCombatState = ActorCombatState.create(
		ActorRef.create(1, 1), FixtureStatTables.profile(&"warrior"), level, NO_CONTRIBUTIONS, diag
	)
	assert_true(diag.is_valid(), diag.summary())
	return state


func _hit(state: ActorCombatState, attack: int) -> void:
	state.apply_damage(DamageRequest.create(ActorRef.create(1, 9), state.actor(), attack))


func _hide() -> StatContribution:
	return StatContribution.create(&"patched_hide", StatBlock.create(30, 0, 1), StatBlock.new())


func test_max_hp_increase_adds_delta_without_full_heal() -> void:
	var state: ActorCombatState = _warrior()
	_hit(state, 102)  # 100 damage vs defense 2 -> hp 120 / 220
	assert_eq(state.hp(), 120)
	var result: StatChangeResult = state.change_stat_inputs(2, NO_CONTRIBUTIONS)  # +20 max HP
	assert_true(result.accepted)
	assert_eq(result.old_max_hp, 220)
	assert_eq(result.new_max_hp, 240)
	assert_eq(state.max_hp(), 240)
	assert_eq(state.hp(), 140, "hp + delta; missing 100 HP unchanged")
	assert_eq(state.max_hp() - state.hp(), 100)


func test_equip_then_unequip_roundtrip_applies_each_change_once() -> void:
	var state: ActorCombatState = _warrior()
	_hit(state, 52)  # 50 damage -> 170
	var items: Array[StatContribution] = [_hide()]
	var equip: StatChangeResult = state.change_stat_inputs(1, items)
	assert_eq([state.max_hp(), state.hp()], [250, 200], "+30 max, +30 hp")
	assert_eq(state.final_stats().defense, 3)
	assert_eq(equip.hp_after, 200)
	var unequip: StatChangeResult = state.change_stat_inputs(1, NO_CONTRIBUTIONS)
	assert_eq([state.max_hp(), state.hp()], [220, 170], "delta -30: missing 50 HP preserved, no heal")
	assert_eq(unequip.hp_before, 200)


func test_decrease_clamps_to_new_max_and_never_kills() -> void:
	var state: ActorCombatState = _warrior()
	var items: Array[StatContribution] = [_hide()]
	state.change_stat_inputs(1, items)
	assert_eq(state.hp(), 250, "full HP preserved at full after increase")
	state.change_stat_inputs(1, NO_CONTRIBUTIONS)
	assert_eq(state.hp(), 220, "full HP stays full: clamp(250 - 30, 1, 220)")
	var tiny: ClassStatProfile = ClassStatProfile.create(&"tiny", &"t", StatBlock.create(10, 1, 0), StatBlock.new())
	var diag := ValidationResult.new()
	var big: Array[StatContribution] = [StatContribution.create(&"big", StatBlock.create(90, 0, 0), StatBlock.new())]
	var fragile: ActorCombatState = ActorCombatState.create(ActorRef.create(1, 2), tiny, 1, big, diag)
	fragile.apply_damage(DamageRequest.create(ActorRef.create(1, 9), fragile.actor(), 100))
	assert_eq(fragile.hp(), 0)
	var living: ActorCombatState = ActorCombatState.create(ActorRef.create(1, 3), tiny, 1, big, diag)
	living.apply_damage(DamageRequest.create(ActorRef.create(1, 9), living.actor(), 99))  # hp 1 of 100
	assert_eq(living.hp(), 1)
	var shrink: StatChangeResult = living.change_stat_inputs(1, NO_CONTRIBUTIONS)  # max 100 -> 10, hp 1
	assert_true(shrink.accepted)
	assert_eq(living.hp(), 1, "clamp(1 - 90, 1, 10) = 1, stays alive")
	assert_true(living.is_alive())


func test_dead_actor_stat_change_refused() -> void:
	var state: ActorCombatState = _warrior()
	var items: Array[StatContribution] = [
		StatContribution.create(&"plate", StatBlock.create(130, 0, 0), StatBlock.new())
	]
	state.change_stat_inputs(1, items)  # 350 / 350
	_hit(state, 10000)
	# Dead (hp 0): stat changes are refused, so an equip change can never act on a corpse.
	var refused: StatChangeResult = state.change_stat_inputs(1, NO_CONTRIBUTIONS)
	assert_false(refused.accepted)
	assert_true(refused.diagnostics.has_issue(ActorCombatState.CODE_ACTOR_DEAD, "hp"))
	assert_eq(state.hp(), 0)
	assert_eq(state.max_hp(), 350, "refusal does not mutate")


func test_same_inputs_reapplied_change_nothing() -> void:
	var state: ActorCombatState = _warrior()
	_hit(state, 52)
	var items: Array[StatContribution] = [_hide()]
	state.change_stat_inputs(1, items)
	var hp_after_first: int = state.hp()
	var again: StatChangeResult = state.change_stat_inputs(1, items)
	assert_true(again.accepted)
	assert_eq(again.new_max_hp - again.old_max_hp, 0)
	assert_eq(state.hp(), hp_after_first, "reconciliation is applied once, never twice")
	assert_eq(state.max_hp(), 250)


func test_multi_level_change_in_one_call_reconciles_once() -> void:
	var state: ActorCombatState = _warrior()
	_hit(state, 52)  # 170 / 220
	state.change_stat_inputs(4, NO_CONTRIBUTIONS)  # +60 max HP in one step
	assert_eq([state.max_hp(), state.hp()], [280, 230])


func test_invalid_change_rejected_without_mutation() -> void:
	var state: ActorCombatState = _warrior()
	_hit(state, 52)
	var hp_before: int = state.hp()
	var bad_level: StatChangeResult = state.change_stat_inputs(0, NO_CONTRIBUTIONS)
	assert_false(bad_level.accepted)
	assert_true(bad_level.diagnostics.has_issue(ValidationResult.CODE_OUT_OF_RANGE, "level"))
	var negative: Array[StatContribution] = [
		StatContribution.create(&"bad", StatBlock.create(-5, 0, 0), StatBlock.new())
	]
	var bad_item: StatChangeResult = state.change_stat_inputs(1, negative)
	assert_false(bad_item.accepted)
	assert_eq(state.hp(), hp_before)
	assert_eq(state.max_hp(), 220)
	assert_eq(state.level(), 1)
	assert_eq(state.final_stats().attack, 18)


func test_damage_uses_stats_current_at_resolution() -> void:
	var state: ActorCombatState = _warrior()  # defense 2
	var before: DamageResult = state.apply_damage(DamageRequest.create(ActorRef.create(1, 9), state.actor(), 10))
	assert_eq(before.damage, 8)
	var items: Array[StatContribution] = [_hide()]  # defense 3
	state.change_stat_inputs(1, items)
	var after: DamageResult = state.apply_damage(DamageRequest.create(ActorRef.create(1, 9), state.actor(), 10))
	assert_eq(after.damage, 7, "equip in phase 0 affects that tick's damage")


func test_roundtrip_is_neutral_for_injured_actor() -> void:
	var state: ActorCombatState = _warrior()
	_hit(state, 102)  # 120/220
	var plate: Array[StatContribution] = [
		StatContribution.create(&"plate", StatBlock.create(165, 0, 0), StatBlock.new())
	]
	state.change_stat_inputs(1, plate)
	assert_eq([state.hp(), state.max_hp()], [285, 385])
	state.change_stat_inputs(1, NO_CONTRIBUTIONS)
	assert_eq([state.hp(), state.max_hp()], [120, 220], "not healed")
	for i: int in 3:
		state.change_stat_inputs(1, plate)
		state.change_stat_inputs(1, NO_CONTRIBUTIONS)
	assert_eq(state.hp(), 120, "repeated roundtrips grant no healing")


func test_unequip_below_one_floors_at_one_and_reequip_adds_delta() -> void:
	var state: ActorCombatState = _warrior()
	var plate: Array[StatContribution] = [
		StatContribution.create(&"plate", StatBlock.create(165, 0, 0), StatBlock.new())
	]
	state.change_stat_inputs(1, plate)
	_hit(state, 287)  # 285 damage -> 100/385
	assert_eq(state.hp(), 100)
	state.change_stat_inputs(1, NO_CONTRIBUTIONS)
	assert_eq([state.hp(), state.max_hp()], [1, 220], "100 - 165 < 1 floors at 1")
	assert_true(state.is_alive())
	state.change_stat_inputs(1, plate)
	assert_eq([state.hp(), state.max_hp()], [166, 385])
