extends GutTest
## C03/C07/R01: typed rows use existing HP authority and one D15-h reconciliation.

const NO_TYPED: Array[TypedStatContribution] = []


func _profile() -> ClassStatProfile:
	var base := StatBlock.create(100, 100, 32)
	base.magic_atk = 80
	base.magic_def = 15
	base.attack_speed = 10000
	base.cast_speed = 10000
	base.projectile_speed = 10000
	base.move_speed = 120.0
	return ClassStatProfile.create(&"fixture_base", &"v101_w1", base, StatBlock.create(5, 0, 0))


func _spawn(rows: Array[TypedStatContribution] = NO_TYPED) -> ActorCombatState:
	var diag := ValidationResult.new()
	var state := ActorCombatState.create_v101(ActorRef.create(1, 1), _profile(), 1, rows, diag)
	assert_true(diag.is_valid(), diag.summary())
	assert_not_null(state)
	return state


func _row(id: StringName, stat: StringName, amount: int) -> TypedStatContribution:
	return TypedStatContribution.create(id, stat, StatRegistry.FLAT, amount)


func _hurt(state: ActorCombatState, amount: int) -> DamageResult:
	# Typed actor fixtures must use the matching spawn contract (PR2-F01).
	var snapshot := state.final_stats()
	snapshot.physical_atk = amount + 32
	return state.apply_damage(DamageRequest.create_v101(ActorRef.create(1, 9), state.actor(),
		snapshot, DamageRequest.PHYSICAL, 10000))


func test_equip_and_remove_preserve_missing_hp_and_reapply_is_neutral() -> void:
	var state := _spawn()
	assert_eq(_hurt(state, 40).applied, 40)
	var rows: Array[TypedStatContribution] = [_row(&"item_chest", StatRegistry.MAX_HP, 20)]
	var equip := state.change_stat_inputs_v101(1, rows)
	assert_true(equip.accepted, equip.diagnostics.summary())
	assert_eq([equip.old_max_hp, equip.new_max_hp, equip.hp_before, equip.hp_after], [100, 120, 60, 80])
	assert_true(state.change_stat_inputs_v101(1, rows).accepted)
	assert_eq(state.hp(), 80)
	assert_true(state.change_stat_inputs_v101(1, NO_TYPED).accepted)
	assert_eq([state.max_hp(), state.hp()], [100, 60])


func test_live_gear_clamps_hp_without_healing_on_repeated_swaps() -> void:
	var rows: Array[TypedStatContribution] = [_row(&"item_chest", StatRegistry.MAX_HP, 100)]
	var state := _spawn(rows)
	var preview := state.preview_stat_inputs_v101(1, NO_TYPED, null, null, true)
	assert_eq(preview.hp_after, 100)
	assert_eq(state.hp(), 200)
	assert_true(state.change_stat_inputs_v101(1, NO_TYPED, null, null, true).accepted)
	assert_eq(state.hp(), preview.hp_after)
	assert_eq(_hurt(state, 99).applied, 99)
	for cycle: int in 3:
		assert_eq(state.preview_stat_inputs_v101(1, rows, null, null, true).hp_after, 1)
		assert_true(state.change_stat_inputs_v101(1, rows, null, null, true).accepted)
		assert_eq([state.hp(), state.max_hp()], [1, 200])
		assert_true(state.change_stat_inputs_v101(1, NO_TYPED, null, null, true).accepted)
		assert_eq([state.hp(), state.max_hp()], [1, 100])
	assert_true(state.change_stat_inputs_v101(2, NO_TYPED).accepted)
	assert_eq([state.hp(), state.max_hp()], [6, 105])


func test_level_and_attribute_and_item_rows_commit_in_one_reconcile() -> void:
	var state := _spawn()
	_hurt(state, 30)
	var allocation := AttributeAllocation.new()
	assert_true(allocation.grant_levels(1, 2, &"base"))
	assert_true(allocation.allocate(&"vit", 3))
	var rules: Array[AttributeScalingRule] = [
		AttributeScalingRule.create(&"vit", StatRegistry.MAX_HP, StatRegistry.FLAT, 2)
	]
	var diag := ValidationResult.new()
	var rows := AttributeScalingRule.resolve(allocation, &"fixture_growth", rules, diag)
	assert_true(diag.is_valid(), diag.summary())
	rows.append(_row(&"item_chest", StatRegistry.MAX_HP, 20))
	rows.append(_row(&"item_wand", StatRegistry.MAGIC_ATK, 20))
	var change := state.change_stat_inputs_v101(2, rows)
	assert_true(change.accepted, change.diagnostics.summary())
	assert_eq(state.level(), 2)
	assert_eq([state.max_hp(), state.hp()], [131, 101])
	assert_eq(state.final_stats().magic_atk, 100)
	assert_eq(state.final_stats().physical_atk, 100)
	assert_eq(state.max_hp() - state.hp(), 30)


func test_invalid_contribution_or_level_leaves_every_stat_unchanged() -> void:
	var state := _spawn()
	_hurt(state, 30)
	var before := state.final_stats()
	var rows: Array[TypedStatContribution] = [
		_row(&"item_chest", StatRegistry.MAX_HP, 20),
		_row(&"bad", &"unknown_stat", 1),
	]
	var change := state.change_stat_inputs_v101(2, rows)
	assert_false(change.accepted)
	assert_true(change.diagnostics.has_code(StatRegistry.CODE_UNKNOWN_STAT))
	assert_eq([change.old_max_hp, change.new_max_hp, change.hp_before, change.hp_after], [100, 100, 70, 70])
	# V101-D89: the typed level bound is the Rank III cap.
	assert_false(state.change_stat_inputs_v101(201, NO_TYPED).accepted)
	assert_eq(state.level(), 1)
	assert_eq(state.hp(), 70)
	assert_true(state.final_stats().equals(before))


func test_dead_pending_and_consumed_reject_stat_mutation() -> void:
	var state := _spawn()
	assert_true(_hurt(state, 1000).killed)
	var rows: Array[TypedStatContribution] = [_row(&"item_chest", StatRegistry.MAX_HP, 20)]
	var rejected := state.change_stat_inputs_v101(2, rows)
	assert_false(rejected.accepted)
	assert_true(rejected.diagnostics.has_issue(ActorCombatState.CODE_ACTOR_DEAD, "hp"))
	assert_true(state.is_death_pending())
	assert_not_null(state.consume_death(10, 1))
	assert_false(state.change_stat_inputs_v101(2, rows).accepted)
	assert_eq([state.hp(), state.max_hp(), state.level()], [0, 100, 1])
	assert_null(state.consume_death(11, 2))


func test_shrink_to_one_uses_existing_floor_rule() -> void:
	var rows: Array[TypedStatContribution] = [_row(&"item_chest", StatRegistry.MAX_HP, 20)]
	var state := _spawn(rows)
	_hurt(state, 119)
	assert_eq(state.hp(), 1)
	assert_true(state.change_stat_inputs_v101(1, NO_TYPED).accepted)
	assert_eq([state.hp(), state.max_hp()], [1, 100])
	assert_true(state.is_alive())


func test_stat_contract_cannot_change_mid_attempt() -> void:
	# Construct each typed empty array at runtime; distinct typed constants with
	# identical empty literals were observed to alias the wrong element type in CI.
	var no_legacy: Array[StatContribution] = []
	var no_typed: Array[TypedStatContribution] = []
	var state := _spawn(no_typed)
	var denied := state.change_stat_inputs(2, no_legacy)
	assert_false(denied.accepted)
	assert_true(denied.diagnostics.has_code(ActorCombatState.CODE_STAT_CONTRACT_MISMATCH))
	assert_eq(state.final_stats().attack_speed, 10000)
	var diag := ValidationResult.new()
	var legacy := ActorCombatState.create(ActorRef.create(1, 2), _profile(), 1, no_legacy, diag)
	assert_true(diag.is_valid(), diag.summary())
	denied = legacy.change_stat_inputs_v101(2, no_typed)
	assert_false(denied.accepted)
	assert_true(denied.diagnostics.has_code(ActorCombatState.CODE_STAT_CONTRACT_MISMATCH))
	assert_eq(legacy.level(), 1)
	assert_true(legacy.change_stat_inputs(2, no_legacy).accepted)
	assert_eq(legacy.max_hp(), 105)


func test_spawn_and_change_inputs_and_snapshots_do_not_alias() -> void:
	var profile := _profile()
	var row := _row(&"item_chest", StatRegistry.MAX_HP, 20)
	var rows: Array[TypedStatContribution] = [row]
	var diag := ValidationResult.new()
	var state := ActorCombatState.create_v101(ActorRef.create(1, 1), profile, 1, rows, diag)
	assert_true(diag.is_valid(), diag.summary())
	row.value = 100
	profile.base.max_hp = 1
	rows.clear()
	assert_eq(state.max_hp(), 120)
	assert_true(state.change_stat_inputs_v101(1, NO_TYPED).accepted)
	assert_eq(state.max_hp(), 100)
	rows.append(row)
	assert_true(state.change_stat_inputs_v101(1, rows).accepted)
	row.value = 0
	rows.clear()
	var snapshot := state.final_stats()
	snapshot.max_hp = 1
	assert_eq([state.max_hp(), state.hp()], [200, 200])


func test_typed_spawn_rejects_invalid_actor_and_stat_profile() -> void:
	var diag := ValidationResult.new()
	assert_null(ActorCombatState.create_v101(null, _profile(), 1, NO_TYPED, diag))
	assert_true(diag.has_issue(ValidationResult.CODE_NULL_VALUE, "actor"))
	diag = ValidationResult.new()
	var profile := _profile()
	profile.base.attack_speed = 0
	assert_null(ActorCombatState.create_v101(ActorRef.create(1, 1), profile, 1, NO_TYPED, diag))
	assert_true(diag.has_issue(ValidationResult.CODE_OUT_OF_RANGE, "base.attack_speed"))
