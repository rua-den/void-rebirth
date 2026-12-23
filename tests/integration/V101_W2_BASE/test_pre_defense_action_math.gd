extends GutTest
## Generic typed fixtures only. No effective-primary publisher or live content binding.

const ACTIVE: StringName = &"fixture_pre_defense"
const COOLDOWN: StringName = &"fixture_cd"


func _action(split: bool = false, attribute: StringName = &"", bps: int = 0) -> ActionDef:
	var def := ActionDef.new()
	def.action_id = ACTIVE
	def.origin_family_id = &"fixture"
	def.category = ActionDef.WEAPON_ACTIVE
	def.cooldown_group = COOLDOWN
	def.cooldown_ticks = 240
	def.range_units = 35.0
	def.windup_ticks = 8
	def.recovery_ticks = 20
	def.coefficient_bps = 17000
	def.supplemental_attribute_id = attribute
	def.supplemental_coefficient_bps = bps
	def.split_total_pre_defense = split
	if split:
		def.impact_offsets = [8, 13, 18]
		def.stop_on_invalid_original_target = true
	return def


func _stat_block(attack: int, defense: int, hp: int = 100) -> StatBlock:
	var stats := StatBlock.create(hp, attack, defense)
	stats.magic_atk = attack
	stats.magic_def = defense
	stats.attack_speed = StatRegistry.BPS
	stats.cast_speed = StatRegistry.BPS
	stats.projectile_speed = StatRegistry.BPS
	stats.move_speed = 60.0
	return stats


func _combatant(id: int, team: Combatant.Team, position: Vector2) -> Combatant:
	var diag := ValidationResult.new()
	var actor := Combatant.new()
	actor.team = team
	actor.position = position
	var profile := ClassStatProfile.create(&"fixture", &"w1", _stat_block(19, 4), StatBlock.new())
	actor.state = ActorCombatState.create_v101(ActorRef.create(1, id), profile, 1, [], diag)
	assert_true(diag.is_valid(), diag.summary())
	return actor


func _spawn(host: SimulationHost, team: Combatant.Team, position: Vector2, actions: Array[ActionDef]) -> ActorRef:
	var diag := ValidationResult.new()
	var seed := ActorSpawn.new()
	seed.definition_id = &"fixture"
	seed.team = team
	seed.position = position
	seed.profile = ClassStatProfile.create(&"fixture", &"w1", _stat_block(19, 4), StatBlock.new())
	var normal := _action()
	normal.action_id = &"fixture_normal"
	normal.category = ActionDef.NORMAL
	normal.cooldown_group = &"fixture_normal_cd"
	normal.cooldown_ticks = 0
	seed.normal_action_id = normal.action_id
	seed.action_definitions = [normal]
	seed.action_definitions.append_array(actions)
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


func test_exact_decimal_floor_once_and_odd_aggregate_split_before_defense() -> void:
	var stats := _stat_block(19, 10)
	var glove := _action(false, AttributeAllocation.STR, 2000)
	glove.coefficient_bps = 12000
	var raw := ActionDamageMath.capture_total(glove, stats, AttributeAllocation.STR, 19)
	assert_eq(raw, 26, "Floor (22.8 + 3.8) once, not 22 + 3.")
	assert_eq(DamageFormula.compute(raw, 10), 16)
	var dagger := _action(true, AttributeAllocation.AGI, 1000)
	dagger.coefficient_bps = 16000
	raw = ActionDamageMath.capture_total(dagger, stats, AttributeAllocation.AGI, 19)
	assert_eq(raw, 32)
	var shares: Array[int] = []
	var dealt: Array[int] = []
	for index: int in range(3):
		var prepared := ActionDamageMath.impact_share(raw, 3, index)
		shares.append(prepared)
		dealt.append(DamageFormula.compute(prepared, 4))
	assert_eq(shares, [11, 11, 10])
	assert_eq(dealt, [7, 7, 6])
	var magic := _action(false, AttributeAllocation.INT, 1500)
	magic.damage_channel = DamageRequest.MAGIC
	stats.magic_atk = 23
	assert_eq(ActionDamageMath.capture_total(magic, stats, AttributeAllocation.INT, 19), 41)
	assert_eq(DamageFormula.compute(19, 10, 18000), 24, "The historical single-base coefficient still rounds once.")


func test_validation_rejects_partial_ambiguous_and_overflow_inputs_without_coercion() -> void:
	var stats := _stat_block(19, 4)
	var def := _action(false, AttributeAllocation.STR, 2000)
	assert_false(_action(false, &"", 2000).validate().is_valid())
	assert_false(_action(false, &"dex", 2000).validate().is_valid())
	assert_false(_action(false, AttributeAllocation.STR, 0).validate().is_valid())
	assert_false(_action(false, AttributeAllocation.STR, 9223372036854775807).validate().is_valid())
	var invalid_split := _action(true)
	invalid_split.stop_on_invalid_original_target = false
	assert_false(invalid_split.validate().is_valid())
	invalid_split = _action(true, AttributeAllocation.STR, 2000)
	invalid_split.split_total_pre_defense = false
	assert_false(invalid_split.validate().is_valid())
	assert_eq(ActionDamageMath.capture_total(def, stats), -1)
	assert_eq(ActionDamageMath.capture_total(def, null, AttributeAllocation.STR, 19), -1)
	assert_eq(ActionDamageMath.capture_total(def, stats, AttributeAllocation.AGI, 19), -1)
	assert_eq(ActionDamageMath.capture_total(def, stats, AttributeAllocation.STR, -1), -1)
	assert_eq(ActionDamageMath.capture_total(def, stats, AttributeAllocation.STR, 9223372036854775807), -1)
	assert_eq(ActionDamageMath.capture_total(_action(true), stats, AttributeAllocation.STR, 19), -1)
	assert_eq(ActionDamageMath.capture_total(def, _stat_block(9223372036854775807, 4), AttributeAllocation.STR, 19), -1)
	assert_eq(ActionDamageMath.impact_share(32, 0, 0), -1)
	assert_eq(ActionDamageMath.impact_share(32, 3, 3), -1)
	assert_eq(ActionDamageMath.impact_share(32, ActionDef.MAX_IMPACTS + 1, 0), -1)
	var shares := 0
	for index: int in ActionDef.MAX_IMPACTS:
		shares += ActionDamageMath.impact_share(32, ActionDef.MAX_IMPACTS, index)
	assert_eq(shares, 32)
	assert_eq(ActionDamageMath.impact_share(9223372036854775807, 3, 0), -1)
	def.coefficient_bps = DamageRequest.MAX_COEFFICIENT_BPS
	def.supplemental_coefficient_bps = DamageRequest.MAX_COEFFICIENT_BPS
	var upper := ActionDamageMath.capture_total(
		def, _stat_block(StatRegistry.MAX_VALUE, 4), AttributeAllocation.STR, StatRegistry.MAX_VALUE)
	assert_eq(upper, DamageRequest.MAX_PRE_DEFENSE_AMOUNT)
	assert_eq(upper, 200000000)
	assert_eq(ActionDamageMath.capture_total(def, _stat_block(0, 0), AttributeAllocation.STR, 0), 0)


func test_fixture_prepared_damage_still_uses_typed_hp_defense_minimum_and_remaining_hp() -> void:
	var source := _combatant(1, Combatant.Team.PLAYER, Vector2.ZERO)
	var target := _combatant(2, Combatant.Team.ENEMY, Vector2(34, 0))
	var def := _action(false, AttributeAllocation.STR, 2000)
	def.coefficient_bps = 12000
	var stats := source.state.final_stats()
	var request := DamageRequest.create_v101(source.actor(), target.actor(), stats, def.damage_channel, def.coefficient_bps)
	request.pre_defense_amount = ActionDamageMath.capture_total(def, stats, AttributeAllocation.STR, 19)
	assert_eq(request.pre_defense_amount, 26)
	assert_true(target.state.change_stat_inputs_v101(1, [
		TypedStatContribution.create(&"fixture_guard", StatRegistry.PHYSICAL_DEF, StatRegistry.FLAT, 6)
	]).accepted)
	var hit := target.state.apply_damage(request)
	assert_true(hit.accepted)
	assert_eq(hit.applied, 16)
	assert_eq(target.state.hp(), 84)
	request.pre_defense_amount = 0
	assert_eq(target.state.apply_damage(request).applied, 1)
	request.pre_defense_amount = -2
	assert_false(target.state.apply_damage(request).accepted)
	request.pre_defense_amount = DamageRequest.MAX_PRE_DEFENSE_AMOUNT + 1
	assert_false(target.state.apply_damage(request).accepted)
	assert_eq(target.state.hp(), 83)
	var legacy := DamageRequest.create(source.actor(), target.actor(), 19)
	legacy.pre_defense_amount = 26
	assert_false(legacy.validate().is_valid())
	request.pre_defense_amount = 1000
	hit = target.state.apply_damage(request)
	assert_eq(hit.damage, 990)
	assert_eq(hit.applied, 83)
	assert_true(hit.killed)


func test_missing_primary_fails_before_charge_cooldown_and_sequence_reservation() -> void:
	var source := _combatant(1, Combatant.Team.PLAYER, Vector2.ZERO)
	var target := _combatant(2, Combatant.Team.ENEMY, Vector2(34, 0))
	var actors := {1: source, 2: target}
	var scheduler := ActionScheduler.create(1, 9)
	var unbound := _action(false, AttributeAllocation.STR, 2000)
	unbound.category = ActionDef.CLASS_ACTIVE
	unbound.resource_id = &"fixture_resource"
	unbound.resource_cost = 20
	assert_true(scheduler.register_class_actions(source.actor(), &"rank_1", [ACTIVE],
		unbound.resource_id, 100, 30, 0, 60))
	assert_eq(scheduler.submit(source.actor(), target.actor(), unbound), &"")
	var diag := ValidationResult.new()
	assert_true(scheduler.advance(0, actors, diag).is_empty())
	assert_true(diag.has_code(IntentRejection.INVALID_PAYLOAD))
	assert_true(scheduler.take_started().is_empty())
	assert_eq(scheduler.resource_amount(source.actor()), 30)
	assert_eq(scheduler.cooldown_ready_tick(source.actor(), COOLDOWN), 0)
	assert_null(scheduler.active_snapshot(source.actor()))
	assert_eq(scheduler.submit(source.actor(), target.actor(), _action(true)), &"")
	diag = ValidationResult.new()
	scheduler.advance(1, actors, diag)
	assert_true(diag.is_valid(), diag.summary())
	var starts := scheduler.take_started()
	assert_eq(starts.size(), 1)
	if not starts.is_empty():
		assert_eq(starts[0].sequence, 1)
		assert_eq(starts[0].pre_defense_total, 32)
	assert_eq(scheduler.resource_amount(source.actor()), 30)
	assert_eq(scheduler.cooldown_ready_tick(source.actor(), COOLDOWN), 241)


func test_host_split_snapshots_source_attack_and_uses_current_defense_on_each_due_strike() -> void:
	var host := SimulationHost.new()
	assert_true(host.start(1, ValidationResult.new(), 9, &"char_1", true))
	var source := _spawn(host, Combatant.Team.PLAYER, Vector2.ZERO, [_action(true)])
	var target := _spawn(host, Combatant.Team.ENEMY, Vector2(35, 0), [])
	assert_eq(host.submit_attack(AttackIntent.create(1, source, target, ACTIVE)), &"")
	var events := _through(host, 12)
	assert_eq(host.queue_stat_change_v101(source, 1, [
		TypedStatContribution.create(&"fixture_source_charge", StatRegistry.PHYSICAL_ATK, StatRegistry.FLAT, 200)
	]), &"")
	assert_eq(host.queue_stat_change_v101(target, 1, [
		TypedStatContribution.create(&"fixture_target_guard", StatRegistry.PHYSICAL_DEF, StatRegistry.FLAT, 3)
	]), &"")
	events.append_array(_through(host, 13))
	assert_eq(host.queue_stat_change_v101(target, 1, []), &"")
	events.append_array(_through(host, 28))
	var hits := _events(events, SimEvent.ATTACK_HIT)
	assert_eq(hits.map(func(hit: SimEvent) -> int: return hit.impact_index), [0, 1, 2])
	assert_eq(hits.map(func(hit: SimEvent) -> int: return hit.tick), [8, 13, 18])
	assert_eq(hits.map(func(hit: SimEvent) -> int: return hit.applied_damage), [7, 4, 6])
	for hit: SimEvent in hits:
		assert_eq(hit.action_sequence, 1)
		assert_true(hit.other_actor.equals(target))
	assert_eq(_events(events, SimEvent.ACTION_STARTED).size(), 1)
	assert_eq(host.actor_state(source).final_stats().physical_atk, 219)
	assert_eq(host.actor_state(target).hp(), 83)
	host.stop()


func test_host_cancel_or_target_loss_does_not_redistribute_unsent_split_or_refund() -> void:
	for cancel: bool in [false, true]:
		var host := SimulationHost.new()
		assert_true(host.start(1, ValidationResult.new(), 9, &"char_1", true))
		var def := _action(true)
		def.cancel_windows = [Vector2i(9, 10)]
		def.cancel_successors = [ActionDef.NO_SUCCESSOR]
		var source := _spawn(host, Combatant.Team.PLAYER, Vector2.ZERO, [def])
		var target := _spawn(host, Combatant.Team.ENEMY, Vector2(35, 0), [])
		var decoy := _spawn(host, Combatant.Team.ENEMY, Vector2(10, 0), [])
		assert_eq(host.submit_attack(AttackIntent.create(1, source, target, ACTIVE)), &"")
		var early := _events(_through(host, 8), SimEvent.ATTACK_HIT)
		assert_eq(early.size(), 1)
		assert_eq(host.actor_state(target).hp(), 93)
		var later: Array[SimEvent] = []
		if cancel:
			assert_eq(host.cancel_action(source), &"")
		else:
			_through(host, 12)
			assert_eq(host.submit_move(MoveIntent.toward_point(1, target, Vector2(36, 0), 0.0)), &"")
			later.append_array(_through(host, 13))
			assert_eq(host.submit_move(MoveIntent.toward_point(2, target, Vector2(35, 0), 0.0)), &"")
		later.append_array(_through(host, 28))
		assert_eq(_events(later, SimEvent.ACTION_CANCELLED).size(), 1 if cancel else 0)
		assert_eq(_events(later, SimEvent.ACTION_MISSED).size(), 0 if cancel else 1)
		assert_true(_events(later, SimEvent.ATTACK_HIT).is_empty())
		assert_eq(host.actor_state(target).hp(), 93)
		assert_eq(host.actor_state(decoy).hp(), 100)
		assert_eq(host.submit_attack(AttackIntent.create(2, source, target, ACTIVE)), &"")
		var blocked := host.step()
		assert_eq(blocked.rejections.size(), 1)
		if not blocked.rejections.is_empty():
			assert_true(blocked.rejections[0].diagnostics.has_code(IntentRejection.ON_COOLDOWN))
		host.stop()


func test_delivery_rejects_forged_or_unexpected_prepared_total_and_keeps_original_release() -> void:
	for split: bool in [false, true]:
		var source := _combatant(1, Combatant.Team.PLAYER, Vector2.ZERO)
		var target := _combatant(2, Combatant.Team.ENEMY, Vector2(35, 0))
		var actors := {1: source, 2: target}
		var scheduler := ActionScheduler.create(1, 9)
		var delivery := ActionDelivery.create(1, 9)
		assert_eq(scheduler.submit(source.actor(), target.actor(), _action(split)), &"")
		for tick: int in range(9):
			var diag := ValidationResult.new()
			var releases := scheduler.advance(tick, actors, diag)
			assert_true(diag.is_valid(), diag.summary())
			if not releases.is_empty():
				var forged := releases[0].duplicate_instance()
				forged.pre_defense_total = 50
				releases.push_front(forged)
			var impacts := delivery.advance(tick, releases, actors, diag)
			assert_eq(diag.has_code(ActionDelivery.INVALID_RELEASE), tick == 8)
			assert_eq(impacts.size(), 1 if tick == 8 else 0)
		assert_eq(target.state.hp(), 93 if split else 72)
