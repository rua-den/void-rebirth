extends GutTest
## Isolated host red/green witnesses; not an owner catalog or gameplay rollout.

const OLD: StringName = &"fixture_old"
const NEW: StringName = &"fixture_new"


func _definition(family: StringName, active: bool) -> ActionDef:
	var out := ActionDef.new()
	out.origin_family_id = family
	out.action_id = StringName("%s_%s" % [family, "active" if active else "normal"])
	out.category = ActionDef.WEAPON_ACTIVE if active else ActionDef.NORMAL
	out.cooldown_group = &"fixture_active_lane" if active else &"fixture_normal_lane"
	out.cooldown_ticks = 50 if active else 0
	out.range_units = 35.0
	return out


func _profile() -> ClassStatProfile:
	var stats := StatBlock.create(100, 19, 4)
	stats.attack_speed = StatRegistry.BPS
	stats.cast_speed = StatRegistry.BPS
	stats.projectile_speed = StatRegistry.BPS
	stats.move_speed = 60.0
	return ClassStatProfile.create(&"fixture", &"w1", stats, StatBlock.new())


func _primary(family: StringName) -> EffectivePrimarySnapshot:
	var diag := ValidationResult.new()
	var out := EffectivePrimarySnapshot.from_allocation(AttributeAllocation.new(), family, family, [], diag)
	assert_true(diag.is_valid(), diag.summary())
	return out


func _join(host: SimulationHost, team: Combatant.Team, pos: Vector2,
		family: StringName, bonus: int = 0) -> ActorRef:
	var diag := ValidationResult.new()
	var seed := ActorSpawn.new()
	seed.profile = _profile()
	seed.team = team
	seed.position = pos
	seed.definition_id = &"fixture"
	var normal := _definition(family, false)
	seed.normal_action_id = normal.action_id
	seed.action_definitions = [normal, _definition(family, true)]
	if team == Combatant.Team.PLAYER:
		seed.effective_primary = _primary(family)
	if bonus != 0:
		seed.typed_contributions = [
			TypedStatContribution.create(&"fixture_held_roll", StatRegistry.PHYSICAL_ATK, StatRegistry.FLAT, bonus)]
	var actor := host.register_actor(seed, diag)
	assert_true(diag.is_valid(), diag.summary())
	return actor


func _host() -> SimulationHost:
	var host := SimulationHost.new()
	assert_true(host.start(1, ValidationResult.new(), 42, &"char_1", true))
	return host


func test_rebind_cannot_install_same_lane_new_normal_with_the_old_familys_29_attack() -> void:
	var host := _host()
	var player := _join(host, Combatant.Team.PLAYER, Vector2.ZERO, OLD, 10)
	var enemy := _join(host, Combatant.Team.ENEMY, Vector2(30, 0), OLD)
	var state := host.actor_state(player)
	var new_normal := _definition(NEW, false)
	var defs: Array[ActionDef] = [new_normal, _definition(NEW, true)]
	var expected := StatCalculator.calculate_v101(_profile(), 1, [], ValidationResult.new())
	assert_eq(state.final_stats().physical_atk, 29)
	var result := {"stale_committed": true, "paired_committed": false}
	assert_eq(host.queue_boundary_action(player, 1, func() -> void:
		assert_null(host.prepare_weapon_rebind(player, defs, new_normal.action_id, false, _primary(OLD), expected))
		# Reproduce the old same-lane-only callback, now rejected before installing anything.
		var stale := host.prepare_weapon_rebind(player, defs, new_normal.action_id)
		assert_not_null(stale)
		if stale != null:
			result.stale_committed = host.commit_weapon_rebind(player, stale)
	), &"")
	host.step()
	assert_false(result.stale_committed)
	assert_eq(state.final_stats().physical_atk, 29)
	assert_eq(state.effective_primary_snapshot().family_id(), OLD)
	assert_eq(host.submit_attack(AttackIntent.create(1, player, enemy, new_normal.action_id)),
		IntentRejection.INVALID_PAYLOAD, "Old binding remains the only current source.")
	assert_eq(host.actor_state(enemy).hp(), 100)
	assert_eq(host.queue_boundary_action(player, 2, func() -> void:
		var candidate := _primary(NEW)
		var ticket := host.prepare_weapon_rebind(player, defs, new_normal.action_id, false, candidate, expected)
		assert_not_null(ticket)
		if ticket != null:
			assert_true(state.preview_stat_inputs_v101(1, [], candidate).accepted)
			assert_true(state.change_stat_inputs_v101(1, [], candidate).accepted)
			result.paired_committed = host.commit_weapon_rebind(player, ticket)
	), &"")
	host.step()
	assert_true(result.paired_committed)
	assert_eq(state.final_stats().physical_atk, 19)
	assert_eq(state.effective_primary_snapshot().family_id(), NEW)
	assert_eq(host.submit_attack(AttackIntent.create(2, player, enemy, new_normal.action_id)), &"")
	var packet := host.step()
	var hits := packet.events.filter(func(event: SimEvent) -> bool: return event.type == SimEvent.ATTACK_HIT)
	assert_eq(hits.size(), 1)
	if not hits.is_empty():
		assert_eq(hits[0].origin_family_id, NEW)
		assert_eq(hits[0].applied_damage, 15, "A stale old-family normal would deal 25 instead.")
	host.stop()


func test_manual_button_authority_never_invents_a_target_spends_or_resequences_idle_input() -> void:
	var host := _host()
	var player := _join(host, Combatant.Team.PLAYER, Vector2.ZERO, OLD)
	var far := _join(host, Combatant.Team.ENEMY, Vector2(40, 0), OLD)
	assert_eq(host.request_equipped_weapon_active(player), IntentRejection.NO_TARGET)
	assert_true(host.acquire_target(player, TargetPolicy.any()).equals(far))
	assert_eq(host.request_equipped_weapon_active(player), IntentRejection.OUT_OF_REACH)
	assert_eq(host.equipped_weapon_active_status(player).remaining_ticks, 0)
	assert_true(host.remove_actor(far))
	var near := _join(host, Combatant.Team.ENEMY, Vector2(35, 0), OLD)
	assert_true(host.acquire_target(player, TargetPolicy.any()).equals(near))
	assert_true(host.equipped_weapon_active_status(player).ready)
	assert_eq(host.request_equipped_weapon_active(player), &"")
	assert_eq(host.request_equipped_weapon_active(player), ActionScheduler.QUEUE_FULL)
	assert_eq(host.equipped_weapon_active_status(player).remaining_ticks, 0, "Enqueue never spends cooldown.")
	assert_eq(host.submit_move(MoveIntent.toward_point(1, player, Vector2.ZERO, 0.0)), &"",
		"The manual action never consumed the idle source's next intent sequence.")
	var packet := host.step()
	var starts := packet.events.filter(func(event: SimEvent) -> bool: return event.type == SimEvent.ACTION_STARTED)
	assert_eq(starts.size(), 1)
	if not starts.is_empty():
		assert_eq(starts[0].action_def_id, _definition(OLD, true).action_id)
		assert_true(starts[0].other_actor.equals(near))
	assert_eq(host.equipped_weapon_active_status(player).remaining_ticks, 49)
	assert_eq(host.request_equipped_weapon_active(player), IntentRejection.ON_COOLDOWN)
	host.stop()
	assert_true(host.equipped_weapon_active_status(player).is_empty())
	assert_ne(host.request_equipped_weapon_active(player), &"")
