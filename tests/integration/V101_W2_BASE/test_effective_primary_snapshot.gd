extends GutTest
## Trusted phase-0 fixtures only. Nothing binds these authoring values to normal launch.

const LEVEL: int = 20
const OLD: StringName = &"fixture_old"
const NEW: StringName = &"fixture_new"


func _allocation(strength: int = 0, agility: int = 0, vitality: int = 0, intellect: int = 0) -> AttributeAllocation:
	var diag := ValidationResult.new()
	var earned := AttributeAllocation.earned_for(LEVEL, AttributeAllocation.BASE)
	var ledger := AttributeAllocation.restore(LEVEL, AttributeAllocation.BASE, earned, {
		AttributeAllocation.STR: strength, AttributeAllocation.AGI: agility,
		AttributeAllocation.VIT: vitality, AttributeAllocation.INT: intellect,
	}, earned - strength - agility - vitality - intellect, diag)
	assert_true(diag.is_valid(), diag.summary())
	assert_not_null(ledger)
	return ledger


func _primary(ledger: AttributeAllocation, family: StringName,
		terms: Array[EffectivePrimarySnapshot.PassiveTerm] = []) -> EffectivePrimarySnapshot:
	var diag := ValidationResult.new()
	var snapshot := EffectivePrimarySnapshot.from_allocation(ledger, family, family, terms, diag)
	assert_true(diag.is_valid(), diag.summary())
	assert_not_null(snapshot)
	return snapshot


func _base(attack: int = 19) -> StatBlock:
	var base := StatBlock.create(100, attack, 4)
	base.magic_atk = attack
	base.magic_def = 4
	base.attack_speed = StatRegistry.BPS
	base.cast_speed = StatRegistry.BPS
	base.projectile_speed = StatRegistry.BPS
	base.move_speed = 60.0
	return base


func _normal(family: StringName) -> ActionDef:
	var def := ActionDef.new()
	def.action_id = StringName("fixture_normal_" + String(family))
	def.origin_family_id = family
	def.cooldown_group = &"fixture_normal_cd"
	def.range_units = 35.0
	return def


func _active(family: StringName, attribute: StringName, bps: int = 3500) -> ActionDef:
	var def := ActionDef.new()
	def.action_id = StringName("fixture_active_" + String(family))
	def.origin_family_id = family
	def.category = ActionDef.WEAPON_ACTIVE
	def.cooldown_group = &"fixture_active_cd"
	def.range_units = 35.0
	def.windup_ticks = 8
	def.recovery_ticks = 20
	def.coefficient_bps = 12000
	def.supplemental_attribute_id = attribute
	def.supplemental_coefficient_bps = bps
	return def


func _spawn(family: StringName, primary: EffectivePrimarySnapshot = null, active: ActionDef = null,
		team: Combatant.Team = Combatant.Team.PLAYER, pos: Vector2 = Vector2.ZERO) -> ActorSpawn:
	var seed := ActorSpawn.new()
	seed.profile = ClassStatProfile.create(&"fixture", &"w1", _base(), StatBlock.new())
	seed.level = LEVEL
	seed.team = team
	seed.position = pos
	seed.definition_id = &"fixture"
	seed.effective_primary = primary
	var normal := _normal(family)
	seed.normal_action_id = normal.action_id
	seed.action_definitions = [normal]
	if active != null:
		seed.action_definitions.append(active)
	return seed


func _host(typed: bool = true) -> SimulationHost:
	var host := SimulationHost.new()
	assert_true(host.start(1, ValidationResult.new(), 19, &"char_1", typed))
	return host


func _join(host: SimulationHost, seed: ActorSpawn) -> ActorRef:
	var diag := ValidationResult.new()
	var ref := host.register_actor(seed, diag)
	assert_true(diag.is_valid(), diag.summary())
	assert_not_null(ref)
	return ref


func _through(host: SimulationHost, tick: int) -> Array[SimEvent]:
	var events: Array[SimEvent] = []
	while host.tick() <= tick:
		var step := host.step()
		assert_true(step.ran)
		assert_true(step.rejections.is_empty())
		events.append_array(step.events)
	return events


func _events(events: Array[SimEvent], kind: StringName) -> Array[SimEvent]:
	return events.filter(func(event: SimEvent) -> bool: return event.type == kind)


func test_allocation_only_fixed_point_and_shared_contribution_source_preserve_spent_points() -> void:
	var ledger := _allocation(20, 0, 20, 0)
	var points := ledger.allocations()
	var terms: Array[EffectivePrimarySnapshot.PassiveTerm] = [
		EffectivePrimarySnapshot.PassiveTerm.create(AttributeAllocation.STR, 300),
		EffectivePrimarySnapshot.PassiveTerm.create(AttributeAllocation.VIT, 500),
	]
	var snap := _primary(ledger, OLD, terms)
	assert_eq(snap.family_id(), OLD)
	assert_eq(snap.value_q(AttributeAllocation.STR), 206000)
	assert_eq(snap.value_q(AttributeAllocation.VIT), 210000)
	assert_eq(snap.value_q(AttributeAllocation.AGI), 0)
	assert_eq(snap.value_q(AttributeAllocation.INT), 0)
	assert_eq(snap.value_q(&"dex"), -1)
	assert_eq(snap.duplicate_snapshot().value_q(AttributeAllocation.STR), 206000)
	terms[0].percent_bps = 9900
	assert_eq(ledger.allocations(), points)
	assert_eq(snap.value_q(AttributeAllocation.STR), 206000, "The authored passive and ledger are not retained by reference.")
	var rules: Array[AttributeScalingRule] = [
		AttributeScalingRule.create(AttributeAllocation.STR, StatRegistry.PHYSICAL_ATK, StatRegistry.FLAT, 3),
		AttributeScalingRule.create(AttributeAllocation.STR, StatRegistry.PHYSICAL_DEF, StatRegistry.FLAT, -3),
		AttributeScalingRule.create(AttributeAllocation.VIT, StatRegistry.MAX_HP, StatRegistry.FLAT, 2),
	]
	var diag := ValidationResult.new()
	var rows := AttributeScalingRule.resolve_effective(snap, &"fixture_source", rules, diag)
	assert_true(diag.is_valid(), diag.summary())
	assert_eq(rows.map(func(row: TypedStatContribution) -> int: return row.value), [61, -61, 42])
	var legacy := AttributeScalingRule.resolve(ledger, &"fixture_source", rules, diag)
	assert_true(diag.is_valid(), diag.summary())
	assert_eq(legacy.map(func(row: TypedStatContribution) -> int: return row.value), [60, -60, 40])
	var active := _active(OLD, AttributeAllocation.STR)
	assert_eq(ActionDamageMath.capture_total(active, _base(), AttributeAllocation.STR, 20), 29)
	assert_eq(ActionDamageMath.capture_authoritative_total(active, _base(), snap), 30,
		"19x1.2+20.6x.35 crosses 30; neither spent points nor rounded whole primary is used.")
	assert_eq(ActionDamageMath.capture_authoritative_total(active, _base(), _primary(ledger, NEW)), -1)
	var precision := _primary(_allocation(1), OLD, [EffectivePrimarySnapshot.PassiveTerm.create(AttributeAllocation.STR, 1)])
	assert_eq(precision.value_q(AttributeAllocation.STR), 10001)
	var large := _active(OLD, AttributeAllocation.STR, 9999)
	large.coefficient_bps = DamageRequest.MAX_COEFFICIENT_BPS
	assert_eq(ActionDamageMath.capture_authoritative_total(large, _base(StatRegistry.MAX_VALUE), precision),
		100000000, "Above 2^53 the exact numerator is one below the next damage step, never rounded as a float.")


func test_malformed_input_group_does_not_publish_a_known_zero_snapshot() -> void:
	var ledger := _allocation()
	var diag := ValidationResult.new()
	assert_null(EffectivePrimarySnapshot.from_allocation(ledger, OLD, &"", [], diag))
	assert_false(diag.is_valid())
	diag = ValidationResult.new()
	assert_null(EffectivePrimarySnapshot.from_allocation(ledger, OLD, NEW, [], diag))
	assert_false(diag.is_valid())
	for bad: Array in [
		[EffectivePrimarySnapshot.PassiveTerm.create(&"dex", 300)],
		[EffectivePrimarySnapshot.PassiveTerm.create(AttributeAllocation.STR, 0)],
		[EffectivePrimarySnapshot.PassiveTerm.create(AttributeAllocation.AGI, 10001)],
		[EffectivePrimarySnapshot.PassiveTerm.create(AttributeAllocation.VIT, 9223372036854775807)],
		[EffectivePrimarySnapshot.PassiveTerm.create(AttributeAllocation.STR, 300), EffectivePrimarySnapshot.PassiveTerm.create(AttributeAllocation.STR, 500)],
		[null],
	]:
		var typed_bad: Array[EffectivePrimarySnapshot.PassiveTerm] = []
		typed_bad.assign(bad)
		diag = ValidationResult.new()
		assert_null(EffectivePrimarySnapshot.from_allocation(ledger, OLD, OLD, typed_bad, diag))
		assert_false(diag.is_valid())
	assert_false(EffectivePrimarySnapshot.new().validate().is_valid())
	var zero := _primary(ledger, OLD)
	assert_true(zero.validate().is_valid())
	assert_eq(zero.value_q(AttributeAllocation.STR), 0)


func test_initial_admission_only_allows_trusted_typed_player_bound_family() -> void:
	var host := _host()
	var snap := _primary(_allocation(20), OLD)
	var diag := ValidationResult.new()
	assert_null(host.register_actor(_spawn(NEW, snap), diag))
	assert_true(diag.has_code(IntentRejection.INVALID_PAYLOAD))
	diag = ValidationResult.new()
	assert_null(host.register_actor(_spawn(OLD, snap, null, Combatant.Team.ENEMY), diag))
	assert_true(diag.has_code(IntentRejection.INVALID_PAYLOAD))
	diag = ValidationResult.new()
	assert_null(host.register_actor(_spawn(OLD, EffectivePrimarySnapshot.new()), diag))
	assert_false(diag.is_valid())
	var player := _join(host, _spawn(OLD, snap))
	assert_eq(player.actor_id, 1, "Rejected admissions did not consume scope or actor identity.")
	assert_eq(host.actor_state(player).effective_primary_snapshot().value_q(AttributeAllocation.STR), 200000)
	host.stop()
	var legacy := _host(false)
	var legacy_seed := ActorSpawn.from_fixture(&"warrior", Combatant.Team.PLAYER, Vector2.ZERO)
	assert_not_null(legacy_seed)
	if legacy_seed != null:
		legacy_seed.effective_primary = snap
		diag = ValidationResult.new()
		assert_null(legacy.register_actor(legacy_seed, diag))
		assert_true(diag.has_code(IntentRejection.INVALID_PAYLOAD))
	legacy.stop()


func test_atomic_preview_and_replace_pair_primary_with_stats_and_preserves_hp_delta() -> void:
	var host := _host()
	var first := _primary(_allocation(20, 0, 20), OLD)
	var updated := _primary(_allocation(30, 0, 20), OLD, [EffectivePrimarySnapshot.PassiveTerm.create(AttributeAllocation.VIT, 500)])
	var player := _join(host, _spawn(OLD, first))
	var target := _join(host, _spawn(OLD, null, null, Combatant.Team.ENEMY, Vector2(30, 0)))
	var state := host.actor_state(player)
	var old_witness := state.effective_primary_snapshot()
	var hit := DamageRequest.create_v101(target, player, _base(24), DamageRequest.PHYSICAL, StatRegistry.BPS)
	assert_eq(state.apply_damage(hit).applied, 20)
	var diag := ValidationResult.new()
	var rows := AttributeScalingRule.resolve_effective(updated, &"fixture_boundary", [
		AttributeScalingRule.create(AttributeAllocation.VIT, StatRegistry.MAX_HP, StatRegistry.FLAT, 1)], diag)
	assert_true(diag.is_valid(), diag.summary())
	assert_false(state.preview_stat_inputs_v101(LEVEL, rows).accepted)
	assert_false(state.change_stat_inputs_v101(LEVEL, rows).accepted)
	assert_false(state.change_stat_inputs_v101(LEVEL, rows, EffectivePrimarySnapshot.new()).accepted)
	assert_false(state.change_stat_inputs_v101(LEVEL, [
		TypedStatContribution.create(&"fixture_boundary", &"unknown", StatRegistry.FLAT, 10)], updated).accepted)
	assert_eq(state.hp(), 80)
	assert_eq(state.max_hp(), 100)
	assert_eq(state.effective_primary_snapshot().value_q(AttributeAllocation.STR), 200000)
	assert_false(host.actor_state(target).change_stat_inputs_v101(LEVEL, [], updated).accepted)
	assert_null(host.actor_state(target).effective_primary_snapshot())
	var result := {"preview_hp": -1, "committed": false}
	assert_eq(host.queue_boundary_action(player, 1, func() -> void:
		var preview := state.preview_stat_inputs_v101(LEVEL, rows, updated)
		assert_true(preview.accepted, preview.diagnostics.summary())
		result.preview_hp = preview.hp_after
		assert_eq(state.hp(), 80)
		assert_eq(state.effective_primary_snapshot().value_q(AttributeAllocation.STR), 200000)
		var change := state.change_stat_inputs_v101(LEVEL, rows, updated)
		result.committed = change.accepted
		assert_eq(change.hp_after, preview.hp_after)
	), &"")
	assert_true(_through(host, 0).is_empty())
	assert_true(result.committed)
	assert_eq(result.preview_hp, 101)
	assert_eq(state.hp(), 101)
	assert_eq(state.max_hp(), 121)
	assert_eq(state.effective_primary_snapshot().value_q(AttributeAllocation.STR), 300000)
	assert_eq(old_witness.value_q(AttributeAllocation.STR), 200000, "Older detached snapshots remain unchanged.")
	var repeat := state.change_stat_inputs_v101(LEVEL, rows, updated)
	assert_true(repeat.accepted)
	assert_eq(state.hp(), 101, "Repeating the same maximum does not apply a second HP delta.")
	host.stop()


func test_real_host_known_zero_can_cast_while_missing_primary_cannot_spend_cooldown() -> void:
	for known: bool in [false, true]:
		var host := _host()
		var def := _active(OLD, AttributeAllocation.STR)
		def.cooldown_ticks = 240
		var primary := _primary(_allocation(), OLD) if known else null
		var seed := _spawn(OLD, primary, def)
		var neutral := def.duplicate_def()
		neutral.action_id = &"fixture_same_lane_neutral"
		neutral.supplemental_attribute_id = &""
		neutral.supplemental_coefficient_bps = 0
		seed.action_definitions.append(neutral)
		var player := _join(host, seed)
		var target := _join(host, _spawn(OLD, null, null, Combatant.Team.ENEMY, Vector2(35, 0)))
		assert_eq(host.submit_attack(AttackIntent.create(1, player, target, def.action_id)), &"")
		if known:
			var hits := _events(_through(host, 8), SimEvent.ATTACK_HIT)
			assert_eq(hits.map(func(hit: SimEvent) -> int: return hit.applied_damage), [18])
		else:
			var rejected := host.step()
			assert_true(rejected.events.is_empty())
			assert_eq(rejected.rejections.size(), 1)
			if not rejected.rejections.is_empty():
				assert_true(rejected.rejections[0].diagnostics.has_code(IntentRejection.INVALID_PAYLOAD))
			assert_eq(host.submit_attack(AttackIntent.create(2, player, target, neutral.action_id)), &"")
			var starts := _events(_through(host, 1), SimEvent.ACTION_STARTED)
			assert_eq(starts.map(func(cast: SimEvent) -> int: return cast.action_sequence), [1])
		host.stop()


func test_dagger_fixture_keeps_frozen_primary_and_uses_current_defense_for_each_ordinal() -> void:
	var host := _host()
	var def := _active(OLD, AttributeAllocation.AGI, 1000)
	def.coefficient_bps = 16000
	def.impact_offsets = [8, 13, 18]
	def.stop_on_invalid_original_target = true
	def.split_total_pre_defense = true
	var player := _join(host, _spawn(OLD, _primary(_allocation(0, 19), OLD), def))
	var target := _join(host, _spawn(OLD, null, null, Combatant.Team.ENEMY, Vector2(35, 0)))
	var decoy := _join(host, _spawn(OLD, null, null, Combatant.Team.ENEMY, Vector2(10, 0)))
	assert_eq(host.submit_attack(AttackIntent.create(1, player, target, def.action_id)), &"")
	var events := _through(host, 8)
	var replacement := _primary(_allocation(0, 40), OLD)
	var state := host.actor_state(player)
	assert_eq(host.queue_boundary_action(player, 1, func() -> void:
		assert_true(state.change_stat_inputs_v101(LEVEL, [
			TypedStatContribution.create(&"fixture_boost", StatRegistry.PHYSICAL_ATK, StatRegistry.FLAT, 99)],
			replacement).accepted)
	), &"")
	events.append_array(_through(host, 12))
	assert_eq(host.queue_stat_change_v101(target, LEVEL, [
		TypedStatContribution.create(&"fixture_guard", StatRegistry.PHYSICAL_DEF, StatRegistry.FLAT, 3)]), &"")
	events.append_array(_through(host, 13))
	assert_eq(host.queue_stat_change_v101(target, LEVEL, []), &"")
	events.append_array(_through(host, 18))
	var hits := _events(events, SimEvent.ATTACK_HIT)
	assert_eq(hits.map(func(hit: SimEvent) -> int: return hit.applied_damage), [7, 4, 6])
	assert_eq(hits.map(func(hit: SimEvent) -> int: return hit.impact_index), [0, 1, 2])
	for hit: SimEvent in hits:
		assert_true(hit.other_actor.equals(target))
	assert_eq(host.actor_state(target).hp(), 83)
	assert_eq(host.actor_state(decoy).hp(), 100)
	assert_eq(state.effective_primary_snapshot().value_q(AttributeAllocation.AGI), 400000)
	host.stop()


func test_old_admitted_projectile_keeps_its_frozen_family_and_effective_primary_after_rebind() -> void:
	var host := _host()
	var old_active := _active(OLD, AttributeAllocation.INT)
	old_active.delivery_kind = ActionDef.PROJECTILE
	old_active.damage_channel = DamageRequest.MAGIC
	old_active.windup_ticks = 5
	old_active.recovery_ticks = 1
	old_active.projectile_collision = ActionDef.FIXED_ENDPOINT
	old_active.projectile_speed_units_s = 300.0
	old_active.projectile_hit_radius = 1.0
	old_active.projectile_expiry_ticks = 50
	var old_primary := _primary(_allocation(0, 0, 0, 20), OLD, [EffectivePrimarySnapshot.PassiveTerm.create(AttributeAllocation.INT, 300)])
	var player := _join(host, _spawn(OLD, old_primary, old_active))
	var target := _join(host, _spawn(OLD, null, null, Combatant.Team.ENEMY, Vector2(30, 0)))
	assert_eq(host.submit_attack(AttackIntent.create(1, player, target, old_active.action_id)), &"")
	var events := _through(host, 5)
	assert_eq(_events(events, SimEvent.PROJECTILE_RELEASED).size(), 1)
	var new_normal := _normal(NEW)
	var new_active := _active(NEW, AttributeAllocation.INT)
	var new_primary := _primary(_allocation(), NEW)
	var state := host.actor_state(player)
	assert_eq(host.queue_boundary_action(player, 1, func() -> void:
		var token := host.prepare_weapon_rebind(player, [new_normal, new_active], new_normal.action_id)
		assert_not_null(token)
		if token != null:
			assert_true(state.preview_stat_inputs_v101(LEVEL, [], new_primary).accepted)
			assert_true(state.change_stat_inputs_v101(LEVEL, [], new_primary).accepted)
			assert_true(host.commit_weapon_rebind(player, token))
	), &"")
	events.append_array(_through(host, 6))
	assert_eq(state.effective_primary_snapshot().family_id(), NEW)
	assert_eq(state.effective_primary_snapshot().value_q(AttributeAllocation.INT), 0)
	assert_eq(host.submit_attack(AttackIntent.create(2, player, target, new_active.action_id)), &"")
	events.append_array(_through(host, 16))
	var hits := _events(events, SimEvent.ATTACK_HIT)
	assert_eq(hits.map(func(hit: SimEvent) -> StringName: return hit.origin_family_id), [OLD, NEW])
	assert_eq(hits.map(func(hit: SimEvent) -> int: return hit.applied_damage), [26, 18])
	assert_eq(host.actor_state(target).hp(), 56)
	host.stop()
