extends GutTest
## Explicit +20 schema-2 Base starter fixture and real typed stat/scheduler
## boundaries. The owner still does not supply mastery in production.

const HERO: StringName = &"char_1"
const ATTEMPT: int = 41
const LV5_X100: int = 28000


func _content(diag: ValidationResult) -> V101W2PlaytestPolicy:
	var starters: Array[V101W2PlaytestPolicy.StarterRow] = []
	for family: StringName in V101ItemTemplate.TRIAL_FAMILIES:
		var attack := StatRegistry.MAGIC_ATK if family == &"wand" else StatRegistry.PHYSICAL_ATK
		var template := V101W2TrialWeaponDefinitions.compile_schema2_item(family, [&"bronze"],
			[ItemRollRule.create(&"bronze", &"", attack, StatRegistry.FLAT, 20, 20)], [], diag)
		starters.append(V101W2PlaytestPolicy.StarterRow.create(template,
			[ItemRolledValue.create(&"", attack, StatRegistry.FLAT, 20)]))
	return V101W2PlaytestPolicy.create(starters, diag)


func _context(level: int = 5, rank: StringName = &"base", cls: StringName = &"base") -> V101LoadoutContext:
	var ctx := V101LoadoutContext.new()
	ctx.character_id = HERO
	ctx.level = level
	ctx.rank_id = rank
	ctx.class_id = cls
	var diag := ValidationResult.new()
	var earned := AttributeAllocation.earned_for(level, rank)
	ctx.allocation = AttributeAllocation.restore(level, rank, earned,
		{&"str": 0, &"agi": 0, &"vit": 0, &"int": 0}, earned, diag)
	ctx.w2_playtest = _content(diag)
	ctx.family_rules = {&"sword": [], &"slingshot": [], &"wand": [], &"gloves": [], &"dagger": []}
	assert_true(diag.is_valid(), diag.summary())
	return ctx


func _owned(ctx: V101LoadoutContext) -> V101ProfileItems:
	var diag := ValidationResult.new()
	var blank := V101ProfileItems.restore(ctx.w2_playtest.catalog(diag),
		{}, {HERO: {"inventory": [], "equipment": {}}}, [], 1, diag)
	var items := ctx.w2_playtest.stage_new_starters(blank, HERO, diag)
	assert_true(diag.is_valid(), diag.summary())
	assert_not_null(items)
	return items


func _equip(ctx: V101LoadoutContext, items: V101ProfileItems, family: StringName) -> V101ProfileItems:
	var diag := ValidationResult.new()
	var id := StringName("item_%d" % (V101ItemTemplate.TRIAL_FAMILIES.find(family) + 1))
	var staged := items.stage_equip(HERO, id, ctx.class_id, ctx.rank_id, ctx.level, true, diag)
	assert_true(diag.is_valid(), diag.summary())
	assert_not_null(staged)
	return staged


func _attach(ctx: V101LoadoutContext, banks: Dictionary, career: StringName = &"") -> void:
	var scope := V101WeaponMasteryRules.Scope.create(HERO, ctx.mastery_attempt_id, ctx.rank_id,
		ctx.level, career)
	ctx.w2_mastery = V101LoadoutContext.MasteryInput.create(scope, banks, ctx.actor_ref)


func _binding(items: V101ProfileItems, ctx: V101LoadoutContext) -> V101W2PlaytestPolicy.BoundLoadout:
	var diag := ValidationResult.new()
	var bound := V101LoadoutTransaction.resolve_playtest_binding(items, ctx, diag)
	assert_true(diag.is_valid(), diag.summary())
	assert_not_null(bound)
	return bound


func _mastery_rows(binding: V101W2PlaytestPolicy.BoundLoadout) -> Array:
	return binding.rows.filter(func(row: TypedStatContribution) -> bool:
		return row.source_id == V101LoadoutTransaction.MASTERY_LV5_SOURCE)


func _primary_values(primary: EffectivePrimarySnapshot) -> Array:
	return [primary.family_id(), primary.value_q(&"str"), primary.value_q(&"agi"),
		primary.value_q(&"vit"), primary.value_q(&"int")]


func _rebind(host: SimulationHost, actor: ActorRef, level: int, bound: V101W2PlaytestPolicy.BoundLoadout,
		same: bool, command_id: int) -> void:
	var done := [false]
	var callback := func() -> void:
		var state := host.actor_state(actor)
		var token := host.prepare_weapon_rebind(actor, bound.actions, bound.actions[0].action_id,
			same, bound.primary, bound.final_stats)
		assert_not_null(token)
		if token == null:
			return
		assert_true(state.change_stat_inputs_v101(level, bound.rows, bound.primary).accepted)
		done[0] = host.commit_weapon_rebind(actor, token)
	assert_eq(host.queue_boundary_action(actor, command_id, callback), &"")
	host.step()
	assert_true(done[0], "Expected the real paired host boundary.")


func test_real_w2_level_five_uses_two_shared_stat_rows_and_keeps_hp_action_clock_and_defense() -> void:
	var ctx := _context()
	var sword := _equip(ctx, _owned(ctx), &"sword")
	var plain := _binding(sword, ctx)
	assert_eq([plain.final_stats.physical_atk, plain.final_stats.magic_atk], [129, 84])  # P0-WP01: +4 Base growth at Lv.5 (was 125/80)
	assert_eq(_mastery_rows(plain).size(), 0)
	var diag := ValidationResult.new()
	var host := SimulationHost.new()
	assert_true(host.start(5, diag, ATTEMPT, HERO, true))
	var actor := host.register_actor(plain.player_spawn(HERO, ctx.level, Vector2.ZERO), diag)
	var foe := V101W1BattleContent.enemy_spawn(&"grunt", Vector2(24, 0), 1)
	foe.profile.base.max_hp = 5000
	var enemy := host.register_actor(foe, diag)
	assert_true(diag.is_valid(), diag.summary())
	assert_false(actor.is_none())
	assert_false(enemy.is_none())
	var state := host.actor_state(actor)
	if state == null:
		host.stop()
		return
	var direct := DamageRequest.create_v101(enemy, actor, StatBlock.create(1, 42, 0),
		DamageRequest.PHYSICAL, StatRegistry.BPS)
	assert_eq(state.apply_damage(direct).applied, 40)
	var old_hp := state.hp()
	var stable_primary := state.effective_primary_snapshot()
	assert_eq(host.submit_attack(AttackIntent.create(1, actor, enemy, plain.actions[1].action_id)), &"")
	for i: int in 60:
		host.step()
	var clock := host.equipped_weapon_active_status(actor)
	assert_gt(clock.get("remaining_ticks", 0), 0)
	assert_false(clock.get("ready", true))
	ctx.actor_ref = actor
	ctx.mastery_attempt_id = ATTEMPT
	_attach(ctx, {&"sword": LV5_X100, &"dagger": LV5_X100})
	var advanced := _binding(sword, ctx)
	var mastery_rows := _mastery_rows(advanced)
	assert_eq(mastery_rows.map(func(r: TypedStatContribution) -> Array:
		return [r.stat_id, r.modifier_kind, r.value]), [
			[StatRegistry.PHYSICAL_ATK, StatRegistry.PERCENT_BPS, 1000],
			[StatRegistry.MAGIC_ATK, StatRegistry.PERCENT_BPS, 1000],
		])
	assert_eq(state.final_stats().physical_atk, 129, "Staging must not mutate the host.")
	assert_eq(advanced.rows.size(), plain.rows.size() + 2)
	assert_eq(_primary_values(advanced.primary), _primary_values(stable_primary))
	_rebind(host, actor, ctx.level, advanced, true, 1)
	var expected := plain.final_stats.duplicate_block()
	expected.physical_atk = 141  # +10% of 129 (was 137 of 125)
	expected.magic_atk = 92  # +10% of 84 (was 88 of 80)
	assert_true(state.final_stats().equals(expected), "Only Physical and Magic ATK may change.")
	assert_eq(state.hp(), old_hp)
	assert_eq(state.max_hp(), plain.final_stats.max_hp)
	assert_eq(_primary_values(state.effective_primary_snapshot()), _primary_values(stable_primary))
	var after := host.equipped_weapon_active_status(actor)
	assert_eq(after.action_id, clock.action_id)
	assert_eq(after.remaining_ticks, clock.remaining_ticks - 1)
	assert_eq(after.ready, clock.ready)
	for i: int in 2:
		assert_eq(advanced.actions[i].action_id, plain.actions[i].action_id)
		assert_eq(advanced.actions[i].cooldown_group, plain.actions[i].cooldown_group)
		assert_eq(advanced.actions[i].cooldown_ticks, plain.actions[i].cooldown_ticks)
		assert_eq(advanced.actions[i].windup_ticks, plain.actions[i].windup_ticks)
		assert_eq(advanced.actions[i].recovery_ticks, plain.actions[i].recovery_ticks)
	var wand := _equip(ctx, sword, &"wand")
	var untrained := _binding(wand, ctx)
	assert_eq(_mastery_rows(untrained).size(), 0)
	assert_eq([untrained.final_stats.physical_atk, untrained.final_stats.magic_atk], [104, 109])  # +4 growth at Lv.5 (was 100/105)
	_rebind(host, actor, ctx.level, untrained, false, 2)
	assert_eq(state.final_stats().physical_atk, 104)
	assert_eq(state.final_stats().magic_atk, 109)
	assert_eq(state.hp(), old_hp)
	assert_eq(host.equipped_weapon_active_status(actor).remaining_ticks, clock.remaining_ticks - 2)
	assert_eq(ctx.w2_mastery.banks(), {&"sword": LV5_X100, &"dagger": LV5_X100})
	host.stop()


@warning_ignore("integer_division")
func test_level_cap_and_exact_bank_boundary_and_unrelated_family_never_borrow_mastery() -> void:
	for row: Dictionary in [
			{"level": 4, "banks": {&"sword": V101WeaponMasteryRules.MAX_XP_X100}, "gain": false},
			{"level": 5, "banks": {&"sword": LV5_X100 - 1}, "gain": false},
			{"level": 5, "banks": {&"sword": LV5_X100}, "gain": true},
			{"level": 5, "banks": {&"wand": LV5_X100, &"dagger": LV5_X100}, "gain": false},
			{"level": 5, "banks": {&"sword": V101WeaponMasteryRules.MAX_XP_X100}, "gain": true}]:
		var ctx := _context(row.level)
		# P0-WP01 Base growth: +1 PATK/MATK per level above 1 (Lv.4 +3, Lv.5 +4), mastery is +10% of that total.
		var plain_atk: int = 125 + int(row.level) - 1
		var plain_matk: int = 80 + int(row.level) - 1
		var gain_atk: int = plain_atk * 11 / 10
		var gain_matk: int = plain_matk * 11 / 10
		var sword := _equip(ctx, _owned(ctx), &"sword")
		_attach(ctx, row.banks)
		var bound := _binding(sword, ctx)
		assert_eq(_mastery_rows(bound).size(), 2 if row.gain else 0, str(row))
		assert_eq(bound.final_stats.physical_atk, gain_atk if row.gain else plain_atk, str(row))
		assert_eq(bound.final_stats.magic_atk, gain_matk if row.gain else plain_matk, str(row))
		assert_eq(ctx.w2_mastery.banks(), row.banks, "The cap suppresses a passive, not the stored bank.")


func test_scope_snapshot_detaches_input_and_output_values() -> void:
	var ctx := _context()
	var sword := _equip(ctx, _owned(ctx), &"sword")
	ctx.mastery_attempt_id = ATTEMPT
	ctx.actor_ref = ActorRef.create(5, 1)
	var supplied_ref := ctx.actor_ref.duplicate_ref()
	var scope := V101WeaponMasteryRules.Scope.create(HERO, ATTEMPT, &"base", 5)
	var banks := {&"sword": LV5_X100}
	ctx.w2_mastery = V101LoadoutContext.MasteryInput.create(scope, banks, supplied_ref)
	scope.attempt_id += 1
	supplied_ref.generation += 1
	banks[&"sword"] = 0
	var exposed_scope := ctx.w2_mastery.scope()
	var exposed_actor := ctx.w2_mastery.actor_ref()
	var exposed_bank := ctx.w2_mastery.banks()
	exposed_scope.character_id = &"char_2"
	exposed_actor.actor_id = 2
	exposed_bank[&"sword"] = 0
	assert_eq(_binding(sword, ctx).final_stats.physical_atk, 141)  # +4 growth at Lv.5 (was 137)
	assert_eq(ctx.w2_mastery.scope().attempt_id, ATTEMPT)
	assert_eq(ctx.w2_mastery.banks(), {&"sword": LV5_X100})


func test_invalid_bank_and_wrong_identity_generation_rank_attempt_or_level_fail_closed() -> void:
	var ctx := _context()
	var sword := _equip(ctx, _owned(ctx), &"sword")
	ctx.mastery_attempt_id = ATTEMPT
	ctx.actor_ref = ActorRef.create(5, 1)
	for problem: String in ["character", "attempt", "rank", "level", "actor", "generation", "absent_actor",
			"missing_scope", "negative", "unknown", "double", "unsafe", "non_base_career", "unscoped_live"]:
		var scope := V101WeaponMasteryRules.Scope.create(HERO, ATTEMPT, &"base", 5)
		var ref := ctx.actor_ref.duplicate_ref()
		var bank := {&"sword": LV5_X100}
		match problem:
			"character": scope.character_id = &"char_2"
			"attempt": scope.attempt_id += 1
			"rank": scope.rank_id = &"rank_1"
			"level": scope.character_level += 1
			"actor": ref.actor_id += 1
			"generation": ref.generation += 1
			"absent_actor": ref = null
			"missing_scope": scope = null
			"negative": bank[&"sword"] = -1
			"unknown": bank[&"sword2"] = LV5_X100
			"double": bank[&"sword"] = float(LV5_X100)
			"unsafe": bank[&"sword"] = V101WeaponMasteryRules.MAX_XP_X100 + 1
			"non_base_career": scope.career_family_id = &"sword"
			"unscoped_live":
				scope.attempt_id = 0
				ctx.mastery_attempt_id = 0
		ctx.w2_mastery = V101LoadoutContext.MasteryInput.create(scope, bank, ref)
		var diag := ValidationResult.new()
		assert_null(V101LoadoutTransaction.resolve_playtest_binding(sword, ctx, diag), problem)
		assert_false(diag.is_valid(), problem)
		ctx.mastery_attempt_id = ATTEMPT
	assert_eq(sword.weapon_family(HERO), &"sword")
	assert_eq(sword.inventory(HERO).size(), 4)


func test_rank_one_requires_matching_committed_career_without_borrowing_frozen_banks() -> void:
	var ctx := _context(30, &"rank_1", &"warrior")
	var sword := _equip(ctx, _owned(ctx), &"sword")
	_attach(ctx, {&"sword": LV5_X100, &"wand": LV5_X100 * 2}, &"sword")
	assert_eq(_binding(sword, ctx).final_stats.physical_atk, 169)  # Lv.30: +29 Base growth, +10% (was 137)
	_attach(ctx, {&"wand": LV5_X100 * 2}, &"sword")
	assert_eq(_binding(sword, ctx).final_stats.physical_atk, 154)  # was 125
	_attach(ctx, {&"sword": LV5_X100, &"wand": LV5_X100 * 2}, &"wand")
	var diag := ValidationResult.new()
	assert_null(V101LoadoutTransaction.resolve_playtest_binding(sword, ctx, diag))
	assert_true(diag.has_code(V101LoadoutTransaction.CODE_SCOPE), diag.summary())


func test_legacy_w1_resolution_ignores_even_invalid_opt_in_state() -> void:
	var ctx := _context()
	ctx.w2_playtest = null
	ctx.family_passives = V101W1BattleContent.family_passives()
	var diag := ValidationResult.new()
	var blanks := V101ProfileItems.restore(V101W1BattleContent.item_catalog(),
		{}, {HERO: {"inventory": [], "equipment": {}}}, [], 1, diag)
	var items := blanks.stage_admit(HERO, V101W1BattleContent.starter_id(&"sword"), &"bronze",
		V101W1BattleContent.starter_main_rolls(&"sword"), V101W1BattleContent.starter_affix_rolls(), diag)
	var sword := _equip(ctx, items, &"sword")
	var old_rows := V101LoadoutTransaction.resolve(sword, ctx, diag)
	var old := StatCalculator.calculate_v101(V101W1BattleContent.base_profile(), ctx.level, old_rows, diag)
	ctx.w2_mastery = V101LoadoutContext.MasteryInput.create(null, {&"invalid": -1})
	ctx.mastery_attempt_id = -1
	var rows := V101LoadoutTransaction.resolve(sword, ctx, diag)
	var after := StatCalculator.calculate_v101(V101W1BattleContent.base_profile(), ctx.level, rows, diag)
	assert_true(diag.is_valid(), diag.summary())
	assert_true(old.equals(after))
	assert_eq([after.physical_atk, after.magic_atk, after.max_hp], [125, 80, 224])
	assert_eq(rows.size(), old_rows.size())
	assert_false(rows.any(func(row: TypedStatContribution) -> bool:
		return row.source_id == V101LoadoutTransaction.MASTERY_LV5_SOURCE))
