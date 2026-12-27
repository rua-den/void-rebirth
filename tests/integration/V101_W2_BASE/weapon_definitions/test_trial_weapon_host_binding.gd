extends GutTest
## Isolated typed host witness; does not install unfinished trial content in the live game.
const Definitions = preload("res://game/content/definitions/v101_w2_trial_weapon_definitions.gd")
const Fixture = preload("res://tests/unit/V101_W2_BASE/weapon_definitions/trial_weapon_fixture.gd")


func _fixture_host(family: StringName, distance: float) -> Dictionary:
	var diag := ValidationResult.new()
	var authored := Fixture.profile(family, diag)
	var host := SimulationHost.new()
	assert_true(host.start(1, diag, 5, &"char_1", true), diag.summary())
	if authored == null:
		fail_test(diag.summary())
		return {}
	var profile := V101W1BattleContent.player_spawn(&"char_1", &"sword", 1, Vector2.ZERO, [authored.family_passive()])
	profile.action_definitions = authored.actions()
	profile.normal_action_id = Definitions.normal_id(family)
	var player := host.register_actor(profile, diag)
	var opponent := V101W1BattleContent.enemy_spawn(&"brute", Vector2(distance, 0), 1)
	opponent.profile.base.max_hp = 500
	var target := host.register_actor(opponent, diag)
	assert_true(diag.is_valid(), diag.summary())
	assert_false(player.is_none())
	assert_false(target.is_none())
	if player.is_none() or target.is_none():
		host.stop()
		return {}
	return {"host": host, "player": player, "target": target}


## Step a single authored action; replace no combat timing or HP in the host.
func _run_action(host: SimulationHost, player: ActorRef, target: ActorRef, family: StringName,
		action: ActionDef, sequence: int, request_id: StringName) -> void:
	var from_tick := host.tick()
	var projectile := action.delivery_kind == ActionDef.PROJECTILE
	var contact_delay := 17 if projectile else 0
	var expected_contact := from_tick + action.windup_ticks + contact_delay
	var state := host.actor_state(target)
	var previous_hp := state.hp()
	var formula := DamageFormula.compute(105, state.final_stats().physical_def, action.coefficient_bps)
	assert_eq(host.submit_attack(AttackIntent.create(sequence, player, target, request_id)), &"")
	var start_count := 0
	var release_count := 0
	var hit_count := 0
	while host.tick() <= expected_contact + 1:
		var step := host.step()
		for event: SimEvent in step.events:
			if event.type == SimEvent.ACTION_STARTED:
				start_count += 1
				assert_eq(event.tick, from_tick)
				assert_eq(event.action_def_id, action.action_id)
			elif event.type == SimEvent.PROJECTILE_RELEASED:
				release_count += 1
				assert_eq(event.tick, from_tick + action.windup_ticks)
				assert_eq(event.origin_family_id, family)
			elif event.type == SimEvent.ATTACK_HIT:
				hit_count += 1
				assert_eq(event.tick, expected_contact)
				assert_eq(event.action_def_id, action.action_id)
				assert_eq(event.origin_family_id, family)
				assert_eq(event.attempt_id, 5)
				assert_eq(event.applied_damage, formula)
			elif event.type == SimEvent.ACTION_MISSED:
				fail_test("Unexpected stationary fixture miss: " + String(event.miss_reason))
		if step.tick < expected_contact:
			assert_eq(state.hp(), previous_hp, "No HP change from cast start, pre-contact travel, or cosmetics.")
	assert_eq(start_count, 1)
	assert_eq(release_count, 1 if projectile else 0)
	assert_eq(hit_count, 1)
	assert_eq(state.hp(), previous_hp - formula)
	assert_eq(host.bookkeeping_sizes().typed_flights, 0)


func test_three_new_trial_profiles_bind_to_existing_host_without_runtime_registration() -> void:
	for family: StringName in Definitions.FAMILIES:
		var fixture := _fixture_host(family, 90.0 if family == &"slingshot" else 30.0)
		if fixture.is_empty():
			continue
		var host: SimulationHost = fixture.host
		var player: ActorRef = fixture.player
		var target: ActorRef = fixture.target
		assert_eq(host.actor_state(player).final_stats().physical_atk, 105, "Exactly one current passive contribution.")
		var invalid := &"w2_bow_active"
		assert_eq(host.submit_attack(AttackIntent.create(1, player, target, invalid)), IntentRejection.INVALID_PAYLOAD)
		_run_action(host, player, target, family, Fixture.normal(family), 2, &"")
		while host.tick() < 25:
			host.step()
		_run_action(host, player, target, family, Fixture.active(family), 3, Definitions.active_id(family))
		while host.tick() < 50:
			host.step()
		var hp := host.actor_state(target).hp()
		assert_eq(host.submit_attack(AttackIntent.create(4, player, target, Definitions.active_id(family))), &"")
		var cooldown := host.step()
		assert_true(cooldown.events.is_empty())
		assert_true(cooldown.rejections.any(func(probe: IntentRejection) -> bool:
			return probe.code == IntentRejection.ON_COOLDOWN or probe.diagnostics.has_code(IntentRejection.ON_COOLDOWN)))
		assert_eq(host.actor_state(target).hp(), hp)
		host.stop()


func test_trial_profiles_reject_outside_reach_before_spending_or_releasing() -> void:
	for family: StringName in Definitions.FAMILIES:
		var fixture := _fixture_host(family, 91.0 if family == &"slingshot" else 31.0)
		if fixture.is_empty():
			continue
		var host: SimulationHost = fixture.host
		var player: ActorRef = fixture.player
		var target: ActorRef = fixture.target
		assert_eq(host.submit_attack(AttackIntent.create(1, player, target)), &"")
		var failed := host.step()
		assert_true(failed.events.is_empty())
		assert_true(failed.rejections.any(func(probe: IntentRejection) -> bool:
			return probe.code == IntentRejection.OUT_OF_REACH or probe.diagnostics.has_code(IntentRejection.OUT_OF_REACH)))
		assert_eq(host.actor_state(target).hp(), 500)
		assert_eq(host.bookkeeping_sizes().typed_flights, 0)
		host.stop()


# Test-only data. The 280 normal reach is owner-locked; contact geometry,
# velocity, timing, travel limit, and TTL below exercise the primitive only.
func _first_contact_def(travel: float = 280.0, expiry: int = 61) -> ActionDef:
	var action := Fixture.normal(&"slingshot")
	action.range_units = 280.0
	action.windup_ticks = 2
	action.recovery_ticks = 3
	action.projectile_hit_radius = 1.0
	action.projectile_collision = ActionDef.FIRST_ELIGIBLE_CONTACT
	action.projectile_travel_limit_units = travel
	action.projectile_expiry_ticks = expiry
	return action


func _first_contact_host(normal: ActionDef) -> Dictionary:
	var host := SimulationHost.new()
	var diag := ValidationResult.new()
	assert_true(host.start(1, diag, 61, &"char_1", true))
	var compiled := Definitions.compile(&"slingshot", normal, Fixture.active(&"slingshot"),
		Fixture.passive(&"slingshot"), Fixture.main_rules(), Fixture.affix_rules(), diag)
	assert_not_null(compiled, diag.summary())
	if compiled == null:
		return {"host": host, "source": ActorRef.none()}
	var seed := V101W1BattleContent.player_spawn(&"char_1", &"sword", 1, Vector2.ZERO, [compiled.family_passive()])
	seed.action_definitions = compiled.actions()
	seed.normal_action_id = normal.action_id
	var source := host.register_actor(seed, diag)
	assert_false(source.is_none(), diag.summary())
	return {"host": host, "source": source}


func _body(host: SimulationHost, position: Vector2, radius: float = 0.0,
		team: Combatant.Team = Combatant.Team.ENEMY, speed: float = 0.0) -> ActorRef:
	var seed := V101W1BattleContent.enemy_spawn(&"grunt", position, 1)
	seed.radius = radius
	seed.team = team
	seed.profile.base.max_hp = 500
	seed.profile.base.move_speed = speed
	var diag := ValidationResult.new()
	var ref := host.register_actor(seed, diag)
	assert_not_null(ref, diag.summary())
	return ref


func _until(host: SimulationHost, end_tick: int, arena: ArenaView = null) -> Array[SimEvent]:
	var events: Array[SimEvent] = []
	while host.tick() <= end_tick:
		var step := host.step()
		events.append_array(step.events)
		if arena != null:
			var positions := CombatVisualProjection.actor_positions(host.snapshot())
			arena.apply_typed_combat_events(CombatVisualProjection.resolved_events(step, positions))
	return events


func _events_of(events: Array[SimEvent], kind: StringName) -> Array[SimEvent]:
	return events.filter(func(event: SimEvent) -> bool: return event.type == kind)


func test_first_contact_is_an_explicit_unguided_mode_with_explicit_finite_travel() -> void:
	var legal := _first_contact_def()
	assert_true(legal.validate().is_valid())
	assert_false(legal.sweeps_selected_target())
	assert_true(legal.duplicate_def().first_eligible_contact())
	for invalid: float in [0.0, -1.0, INF, NAN, StatRegistry.MAX_MOVE_SPEED + 1.0]:
		assert_false(_first_contact_def(invalid).validate().is_valid())
	var guided := legal.duplicate_def()
	guided.projectile_guidance = ActionDef.TRACK_LOCKED_TARGET
	assert_false(guided.validate().is_valid())
	guided.projectile_guidance_ticks = 30
	assert_true(guided.validate().is_valid(), "A frontier orb stops tracking before expiry.")
	guided.projectile_guidance_ticks = guided.projectile_expiry_ticks + 1
	assert_false(guided.validate().is_valid())
	var old := Fixture.normal(&"slingshot")
	old.projectile_travel_limit_units = 280.0
	assert_false(old.validate().is_valid())
	assert_true(Fixture.normal(&"slingshot").validate().is_valid(), "No implicit first-body default.")
	var melee := Fixture.normal(&"gloves")
	melee.projectile_travel_limit_units = 1.0
	assert_false(melee.validate().is_valid())


func test_first_contact_uses_earliest_intersection_not_aim_or_actor_order_and_projects_actual_fx() -> void:
	var setup := _first_contact_host(_first_contact_def())
	var host: SimulationHost = setup.host
	var player: ActorRef = setup.source
	var friendly := _body(host, Vector2(6, 0), 2.0, Combatant.Team.PLAYER)
	var decoy := _body(host, Vector2(20, 3), 1.0)
	var later := _body(host, Vector2(61, 0), 1.0)
	var earlier := _body(host, Vector2(60, 0), 1.0)
	var aim := _body(host, Vector2(200, 0))
	var arena := ArenaView.new()
	add_child_autofree(arena)
	arena.fx_layer().set_scope(1, &"char_1", 61)
	arena.fx_layer().bind_player(player.actor_id, &"base")
	assert_eq(host.submit_attack(AttackIntent.create(1, player, aim)), &"")
	var launched_count := 0
	var hits: Array[SimEvent] = []
	for t in 80:
		var step := host.step()
		var positions := CombatVisualProjection.actor_positions(host.snapshot())
		var rows := CombatVisualProjection.resolved_events(step, positions)
		arena.apply_typed_combat_events(rows)
		for row: Dictionary in rows:
			if row.type == SimEvent.PROJECTILE_RELEASED:
				launched_count += 1
				assert_eq(row.target_id, aim.actor_id, "Launch still records the aim reference.")
				assert_eq(row.trajectory.endpoint, Vector2(280, 0), "Travel budget is distinct from distance to aim.")
				assert_eq(row.trajectory.contact_policy, ActionDef.FIRST_ELIGIBLE_CONTACT)
			elif row.type == SimEvent.ATTACK_HIT:
				assert_eq(row.target_id, earlier.actor_id)
				assert_eq(row.target_position, Vector2(60, 0))
				assert_almost_eq(row.projectile_contact_point.x, 57.999, 0.002)
				var effects := arena.fx_layer().live_effects()
				assert_false(effects.any(func(e: Dictionary) -> bool:
					return e.kind == FxEffect.Kind.BOLT or e.kind == FxEffect.Kind.SLASH))
				var sparks := effects.filter(func(e: Dictionary) -> bool: return e.kind == FxEffect.Kind.SPARK)
				assert_eq(sparks.size(), 1)
				if not sparks.is_empty():
					assert_almost_eq((sparks[0].pos as Vector2).x, 57.999, 0.002)
		hits.append_array(_events_of(step.events, SimEvent.ATTACK_HIT))
	assert_eq(launched_count, 1)
	assert_eq(hits.size(), 1, "One nonpiercing contact, no later arrival-as-hit.")
	if not hits.is_empty():
		assert_true(hits[0].other_actor.equals(earlier))
		assert_eq(hits[0].tick, 14)
		assert_eq(hits[0].origin_family_id, &"slingshot")
		assert_eq(host.actor_state(earlier).hp(), 500 - hits[0].applied_damage)
	for other: ActorRef in [friendly, decoy, later, aim]:
		assert_eq(host.actor_state(other).hp(), 500)
	assert_eq(host.bookkeeping_sizes().typed_flights, 0)
	host.stop()


func test_first_contact_keeps_launch_lift_through_a_real_expiry_or_travel_cap_hit() -> void:
	for expires_first: bool in [true, false]:
		var setup := _first_contact_host(_first_contact_def(32.0, 5 if expires_first else 61))
		var host: SimulationHost = setup.host
		var player: ActorRef = setup.source
		var victim := _body(host, Vector2(25.5 if expires_first else 32.5, 0), 1.0)
		var aim := _body(host, Vector2(120, 0))
		var arena := ArenaView.new()
		add_child_autofree(arena)
		var fx := arena.fx_layer()
		fx.set_scope(1, &"char_1", 61)
		fx.bind_player(player.actor_id, &"base")
		fx.set_actor_height(player.actor_id, 80.0)
		fx.set_actor_height(victim.actor_id, 120.0)
		fx.set_actor_height(aim.actor_id, 160.0)
		assert_eq(host.submit_attack(AttackIntent.create(1, player, aim)), &"")
		assert_eq(_events_of(_until(host, 2, arena), SimEvent.PROJECTILE_RELEASED).size(), 1)
		# Subsequent view changes must not alter the detached flight's visual lift.
		fx.set_actor_height(player.actor_id, 140.0)
		var hit: Dictionary = {}
		while host.tick() <= (7 if expires_first else 9):
			var step := host.step()
			# Match MvpGame ordering: completed snapshot sampled before resolved rows.
			fx.sample_typed_flights(step.tick)
			var bolts := fx.live_effects().filter(func(e: Dictionary) -> bool: return e.kind == FxEffect.Kind.BOLT)
			assert_eq(bolts.size(), 1, "Keep the pooled path until the same-tick terminal row.")
			if not bolts.is_empty():
				assert_almost_eq((bolts[0].to as Vector2).y, -41.6, 0.001)
			var rows := CombatVisualProjection.resolved_events(step, CombatVisualProjection.actor_positions(host.snapshot()))
			arena.apply_typed_combat_events(rows)
			for row: Dictionary in rows:
				if row.type == SimEvent.ATTACK_HIT:
					hit = row
		assert_false(hit.is_empty())
		if not hit.is_empty():
			assert_eq(hit.tick, 7 if expires_first else 9)
			assert_eq(hit.target_id, victim.actor_id)
			var contact: Vector2 = hit.projectile_contact_point
			var effects := fx.live_effects()
			var sparks := effects.filter(func(e: Dictionary) -> bool: return e.kind == FxEffect.Kind.SPARK)
			var flashes := effects.filter(func(e: Dictionary) -> bool: return e.kind == FxEffect.Kind.HIT_FLASH)
			assert_eq(sparks.size(), 1)
			assert_eq(flashes.size(), 1)
			if not sparks.is_empty():
				assert_eq(sparks[0].pos, contact + Vector2(0.0, -41.6))
			if not flashes.is_empty():
				assert_eq(flashes[0].actor_id, victim.actor_id)
				assert_eq(flashes[0].pos, hit.target_position + Vector2(0.0, -62.4))
		assert_eq(fx.count_kind(FxEffect.Kind.BOLT), 0)
		assert_eq(host.actor_state(aim).hp(), 500)
		assert_gt(500, host.actor_state(victim).hp())
		host.stop()


func test_first_contact_resolves_equal_fraction_by_actor_ref_and_survives_lost_aim_and_source() -> void:
	var setup := _first_contact_host(_first_contact_def())
	var host: SimulationHost = setup.host
	var player: ActorRef = setup.source
	var first := _body(host, Vector2(60, 1), 1.0)
	var second := _body(host, Vector2(60, -1), 1.0)
	var aim := _body(host, Vector2(100, 0))
	# Fixture-only reorder: give the larger ActorRef the earlier iteration.
	var bodies: Dictionary = host.get("_combatants")
	var prior: Combatant = bodies[first.actor_id]
	bodies.erase(first.actor_id)
	bodies[first.actor_id] = prior
	assert_eq(host.submit_attack(AttackIntent.create(1, player, aim)), &"")
	var launched := _events_of(_until(host, 2), SimEvent.PROJECTILE_RELEASED)
	assert_eq(launched.size(), 1)
	assert_true(host.remove_actor(aim))
	assert_true(host.remove_actor(player))
	var hits := _events_of(_until(host, 75), SimEvent.ATTACK_HIT)
	assert_eq(hits.size(), 1)
	if not hits.is_empty():
		assert_true(hits[0].actor.equals(player), "Detached source keeps original ActorRef after retirement.")
		assert_true(hits[0].other_actor.equals(first), "Equal-time symmetry breaks by stable ActorRef.")
	assert_lt(host.actor_state(first).hp(), 500)
	assert_eq(host.actor_state(second).hp(), 500)
	host.stop()


func test_first_contact_detects_same_time_between_tick_crossing_and_clips_final_interval() -> void:
	for mode: StringName in [&"moving_contact", &"too_late", &"before_cap"]:
		var shortened := mode != &"moving_contact"
		var setup := _first_contact_host(_first_contact_def(32.0 if shortened else 280.0))
		var host: SimulationHost = setup.host
		var player: ActorRef = setup.source
		var x := 32.0 if mode == &"too_late" else (31.0 if shortened else 97.5)
		var y := -9.0 if mode == &"too_late" else (-2.0 if shortened else -6.0)
		var cross := _body(host, Vector2(x, y), 0.0, Combatant.Team.ENEMY, 720.0)
		var aim := _body(host, Vector2(200, 0))
		var arena := ArenaView.new()
		add_child_autofree(arena)
		arena.fx_layer().set_scope(1, &"char_1", 61)
		arena.fx_layer().bind_player(player.actor_id, &"base")
		assert_eq(host.submit_attack(AttackIntent.create(1, player, aim)), &"")
		var crossing_tick := 9 if shortened else 22
		var early := _until(host, crossing_tick - 1, arena)
		assert_eq(_events_of(early, SimEvent.PROJECTILE_RELEASED).size(), 1)
		assert_true(_events_of(early, SimEvent.ATTACK_HIT).is_empty())
		if shortened:
			arena.fx_layer().sample_typed_flights(8, 0.2)
			var bolts := arena.fx_layer().live_effects().filter(func(e: Dictionary) -> bool: return e.kind == FxEffect.Kind.BOLT)
			assert_eq(bolts.size(), 1)
			if not bolts.is_empty():
				assert_almost_eq((bolts[0].to as Vector2).x, 31.0, 0.001,
					"View uses the exact flight duration, not the rounded endpoint tick.")
		assert_eq(host.submit_move(MoveIntent.toward_point(1, cross, Vector2(x, y + 12.0), 0.0)), &"")
		var step := host.step()
		var snap := host.snapshot().find(cross)
		assert_almost_eq(snap.actor.position.y, y + 12.0, 0.001)
		if mode == &"too_late":
			var missed := _events_of(step.events, SimEvent.ACTION_MISSED)
			assert_eq(missed.size(), 1)
			if not missed.is_empty():
				assert_eq(missed[0].miss_reason, ActionDelivery.FIRST_CONTACT_MISS)
			assert_eq(host.actor_state(cross).hp(), 500, "Crossing the bolt line after the fractional cap cannot hit.")
		else:
			var hits := _events_of(step.events, SimEvent.ATTACK_HIT)
			assert_eq(hits.size(), 1, "Both integral target positions are outside radius, but simultaneous swept contact is legal.")
			if not hits.is_empty():
				assert_true(hits[0].other_actor.equals(cross))
				assert_almost_eq(hits[0].projectile_contact_point.y, 0.0, 0.001)
				assert_gt(hits[0].projectile_contact_point.x, 30.0 if shortened else 95.0)
				assert_lt(hits[0].projectile_contact_point.x, 32.0 if shortened else 100.0)
			assert_lt(host.actor_state(cross).hp(), 500)
		assert_true(_events_of(_until(host, 75), SimEvent.ATTACK_HIT).is_empty())
		host.stop()


func test_first_contact_launch_revalidates_280_but_body_can_intersect_at_far_segment_edge() -> void:
	for x: float in [280.0, 280.0005, 280.002]:
		var setup := _first_contact_host(_first_contact_def())
		var host: SimulationHost = setup.host
		var player: ActorRef = setup.source
		var aim := _body(host, Vector2(x, 0), 1.0)
		var outer := _body(host, Vector2(280.5, 0), 1.0)
		assert_eq(host.submit_attack(AttackIntent.create(1, player, aim)), &"")
		var began := host.step()
		var past_reach := x > 280.001
		assert_eq(_events_of(began.events, SimEvent.ACTION_STARTED).size(), 0 if past_reach else 1)
		var flight := _events_of(_until(host, 2), SimEvent.PROJECTILE_RELEASED)
		assert_eq(flight.size(), 0 if past_reach else 1)
		assert_true(host.remove_actor(aim))
		var hits := _events_of(_until(host, 70), SimEvent.ATTACK_HIT)
		assert_eq(hits.size(), 0 if past_reach else 1)
		if not hits.is_empty():
			assert_true(hits[0].other_actor.equals(outer), "Body overlaps the legal flight even though its center cannot serve as an aim.")
			assert_gt(hits[0].swept_target_center.x, 280.0)
			assert_lt(hits[0].projectile_contact_point.x, 280.0)
		assert_eq(host.bookkeeping_sizes().typed_flights, 0)
		host.stop()

	var moving := _first_contact_host(_first_contact_def())
	var host: SimulationHost = moving.host
	var player: ActorRef = moving.source
	var aim := _body(host, Vector2(280, 0), 1.0, Combatant.Team.ENEMY, 120.0)
	assert_eq(host.submit_attack(AttackIntent.create(1, player, aim)), &"")
	assert_eq(_events_of(host.step().events, SimEvent.ACTION_STARTED).size(), 1)
	assert_eq(host.submit_move(MoveIntent.toward_point(1, aim, Vector2(295, 0), 0.0)), &"")
	var after := _until(host, 4)
	assert_true(_events_of(after, SimEvent.PROJECTILE_RELEASED).is_empty())
	var fizzles := _events_of(after, SimEvent.ACTION_MISSED)
	assert_eq(fizzles.size(), 1)
	if not fizzles.is_empty():
		assert_eq(fizzles[0].miss_reason, IntentRejection.OUT_OF_REACH)
	host.stop()


func test_first_contact_preserves_old_family_after_real_phase_zero_rebind_and_clears_on_new_scope() -> void:
	var setup := _first_contact_host(_first_contact_def())
	var host: SimulationHost = setup.host
	var player: ActorRef = setup.source
	var actual := _body(host, Vector2(120, 0), 1.0)
	var aim := _body(host, Vector2(220, 0))
	assert_eq(host.submit_attack(AttackIntent.create(1, player, aim)), &"")
	assert_eq(_events_of(_until(host, 4), SimEvent.PROJECTILE_RELEASED).size(), 1)
	var sword := V101W1BattleContent.player_spawn(&"char_1", &"sword", 1, Vector2.ZERO, [])
	var switched := {"ok": false}
	assert_eq(host.queue_boundary_action(player, 1, func() -> void:
		var ticket := host.prepare_weapon_rebind(player, sword.action_definitions, sword.normal_action_id)
		switched.ok = host.commit_weapon_rebind(player, ticket)
	), &"")
	host.step()
	assert_true(switched.ok)
	assert_eq(host.snapshot().find(player).attack_range, 30.0)
	var hit := _events_of(_until(host, 62), SimEvent.ATTACK_HIT)
	assert_eq(hit.size(), 1)
	if not hit.is_empty():
		assert_true(hit[0].other_actor.equals(actual))
		assert_eq(hit[0].origin_family_id, &"slingshot")
		assert_eq(hit[0].attempt_id, 61)
	host.stop()

	var live := _first_contact_host(_first_contact_def())
	var live_host: SimulationHost = live.host
	var old_player: ActorRef = live.source
	var old_aim := _body(live_host, Vector2(180, 0))
	assert_eq(live_host.submit_attack(AttackIntent.create(1, old_player, old_aim)), &"")
	assert_eq(_events_of(_until(live_host, 2), SimEvent.PROJECTILE_RELEASED).size(), 1)
	assert_eq(live_host.bookkeeping_sizes().typed_flights, 1)
	assert_true(live_host.start(2, ValidationResult.new(), 62, &"char_1", true))
	_body(live_host, Vector2(-120, 0))
	var new_scope_actor := _body(live_host, Vector2(120, 0))
	assert_eq(new_scope_actor.actor_id, old_aim.actor_id)
	assert_ne(new_scope_actor.generation, old_aim.generation)
	assert_eq(live_host.submit_attack(AttackIntent.create(2, old_player, old_aim)), IntentRejection.GENERATION_MISMATCH)
	assert_true(_until(live_host, 62).is_empty())
	assert_eq(live_host.actor_state(new_scope_actor).hp(), 500)
	live_host.stop()


func test_first_contact_expires_without_ever_reopening_after_the_ttl() -> void:
	var setup := _first_contact_host(_first_contact_def(280.0, 5))
	var host: SimulationHost = setup.host
	var player: ActorRef = setup.source
	var aim := _body(host, Vector2(30, 0))
	assert_eq(host.submit_attack(AttackIntent.create(1, player, aim)), &"")
	var events := _until(host, 30)
	assert_eq(_events_of(events, SimEvent.PROJECTILE_RELEASED).size(), 1)
	assert_true(_events_of(events, SimEvent.ATTACK_HIT).is_empty())
	var end := _events_of(events, SimEvent.ACTION_MISSED)
	assert_eq(end.size(), 1)
	if not end.is_empty():
		assert_eq(end[0].tick, 7)
		assert_eq(end[0].miss_reason, ActionDelivery.FLIGHT_EXPIRED)
	assert_eq(host.actor_state(aim).hp(), 500)
	assert_eq(host.bookkeeping_sizes().typed_flights, 0)
	host.stop()


## Synthetic offsets and damage only; none of these definitions enter the runtime catalog.
func _multi_trial_fixture(family: StringName, aim_distance: float, aim_hp: int = 500,
		freeze_heading: bool = false) -> Dictionary:
	var diag := ValidationResult.new()
	var host := SimulationHost.new()
	assert_true(host.start(1, diag, 61, &"char_1", true))
	var active := Fixture.active(family)
	active.windup_ticks = 2
	active.recovery_ticks = 4
	active.impact_offsets = [2, 4, 6]
	if family == &"slingshot":
		active.projectile_collision = ActionDef.FIRST_ELIGIBLE_CONTACT
		active.projectile_travel_limit_units = 140.0
		active.projectile_hit_radius = 1.0
		active.freeze_projectile_heading = freeze_heading
	else:
		active.stop_on_lost_target = true
	var authored := Definitions.compile(family, Fixture.normal(family), active, Fixture.passive(family),
		Fixture.main_rules(), Fixture.affix_rules(), diag)
	assert_not_null(authored, diag.summary())
	if authored == null:
		host.stop()
		return {}
	var seed := V101W1BattleContent.player_spawn(&"char_1", &"sword", 1, Vector2.ZERO, [authored.family_passive()])
	seed.action_definitions = authored.actions()
	seed.normal_action_id = Definitions.normal_id(family)
	var source := host.register_actor(seed, diag)
	var target_seed := V101W1BattleContent.enemy_spawn(&"brute", Vector2(aim_distance, 0), 1)
	target_seed.profile.base.max_hp = aim_hp
	var aim := host.register_actor(target_seed, diag)
	assert_true(diag.is_valid(), diag.summary())
	assert_false(source.is_none())
	assert_false(aim.is_none())
	return {"host": host, "source": source, "aim": aim, "active": active}


func _multi_view_step(host: SimulationHost, arena: ArenaView) -> Dictionary:
	var step := host.step()
	var fx := arena.fx_layer()
	fx.sample_typed_flights(step.tick)
	var rows := CombatVisualProjection.resolved_events(step, CombatVisualProjection.actor_positions(host.snapshot()))
	arena.apply_typed_combat_events(rows)
	return {"step": step, "rows": rows}


func test_sequential_arrow_children_keep_stable_flights_and_real_victim_after_source_retirement() -> void:
	for simultaneous: bool in [false, true]:
		var setup := _multi_trial_fixture(&"slingshot", 90.0)
		if setup.is_empty():
			continue
		var host: SimulationHost = setup.host
		var source: ActorRef = setup.source
		var aim: ActorRef = setup.aim
		var active: ActionDef = setup.active
		var arena := ArenaView.new()
		add_child_autofree(arena)
		var fx := arena.fx_layer()
		fx.set_scope(1, &"char_1", 61)
		fx.bind_player(source.actor_id, &"base")
		var victim := ActorRef.none()
		if not simultaneous:
			victim = _body(host, Vector2(60, 0), 1.0)
		assert_eq(host.submit_attack(AttackIntent.create(1, source, aim, active.action_id)), &"")
		var first := _multi_view_step(host, arena)
		var cast: SimEvent = first.step.events[0]
		assert_eq(cast.type, SimEvent.ACTION_STARTED)
		assert_eq([cast.tick, cast.release_tick, cast.end_tick], [0, 2, 6])
		assert_false(first.rows[0].has("impact_index"), "One cast-start cue, not a child.")
		var sword := V101W1BattleContent.player_spawn(&"char_1", &"sword", 1, Vector2.ZERO, [])
		var launched: Array[int] = []
		var boundaries := {"checked_owed": false, "rebound": false}
		while host.tick() <= 6:
			if host.tick() == 3:
				assert_eq(host.queue_stat_change_v101(source, 1, [
					TypedStatContribution.create(&"fixture_late", StatRegistry.PHYSICAL_ATK, StatRegistry.FLAT, 200)
				]), &"")
			if host.tick() == 6:
				assert_eq(host.queue_boundary_action(source, 1, func() -> void:
					assert_false(bool(host.call(&"can_prepare_weapon_rebind", source)))
					assert_null(host.call(&"prepare_weapon_rebind", source, sword.action_definitions, sword.normal_action_id))
					boundaries.checked_owed = true
				), &"")
			var packet := _multi_view_step(host, arena)
			for row: Dictionary in packet.rows:
				assert_eq(row.type, SimEvent.PROJECTILE_RELEASED)
				assert_eq(row.action_instance_id, cast.action_sequence)
				assert_eq(row.origin_family_id, &"slingshot")
				assert_eq(row.target_id, aim.actor_id)
				assert_eq(row.release_tick, 2 + launched.size() * 2)
				launched.append(int(row.impact_index))
		assert_eq(launched, [0, 1, 2])
		assert_eq(host.bookkeeping_sizes().typed_flights, 3)
		assert_eq(fx.count_kind(FxEffect.Kind.BOLT), 3)
		assert_true(boundaries.checked_owed, "Phase 0 saw an owed final release at the recovery boundary.")
		if not simultaneous:
			assert_eq(host.queue_boundary_action(source, 2, func() -> void:
				var rebind: RefCounted = host.call(&"prepare_weapon_rebind", source, sword.action_definitions, sword.normal_action_id)
				assert_not_null(rebind)
				boundaries.rebound = bool(host.call(&"commit_weapon_rebind", source, rebind))
			), &"")
			_multi_view_step(host, arena)
			assert_true(boundaries.rebound, "All children were admitted before an actual typed weapon rebind.")
			assert_eq(host.submit_attack(AttackIntent.create(2, source, aim, active.action_id)), IntentRejection.INVALID_PAYLOAD)
			assert_eq(host.bookkeeping_sizes().typed_flights, 3)
		assert_true(host.remove_actor(source))
		if simultaneous:
			# A new broad body overlaps all three flight segments on this tick.
			var broad := V101W1BattleContent.enemy_spawn(&"grunt", Vector2(34, 0), 1)
			broad.radius = 33
			broad.profile.base.max_hp = 5
			victim = host.register_actor(broad, ValidationResult.new())
			assert_false(victim.is_none())
		var formula := DamageFormula.compute(105, host.actor_state(victim).final_stats().physical_def,
			active.coefficient_bps)
		var hits: Array[int] = []
		var ticks: Array[int] = []
		var applied: Array[int] = []
		var deaths := 0
		while host.tick() <= 21:
			var packet := _multi_view_step(host, arena)
			for row: Dictionary in packet.rows:
				if row.type == SimEvent.ATTACK_HIT:
					assert_eq(row.action_instance_id, cast.action_sequence)
					assert_eq(row.origin_family_id, &"slingshot")
					assert_eq(row.target_id, victim.actor_id, "Actual contact, not retained aim.")
					assert_eq(row.formula_damage, formula, "Old frozen attack survives source retirement.")
					hits.append(int(row.impact_index))
					ticks.append(int(row.tick))
					applied.append(int(row.applied_damage))
				elif row.type == SimEvent.ACTOR_DIED:
					assert_eq(row.actor_id, victim.actor_id)
					deaths += 1
			assert_eq(fx.count_kind(FxEffect.Kind.BOLT), 3 - hits.size(),
				"Each terminal retires only its matching child, including zero damage in a lethal batch.")
			assert_eq(host.bookkeeping_sizes().typed_flights, 3 - hits.size())
		assert_eq(hits, [0, 1, 2])
		assert_eq(ticks, [7, 7, 7] if simultaneous else [14, 16, 18])
		assert_eq(applied, [5, 0, 0] if simultaneous else [formula, formula, formula])
		assert_eq(deaths, 1 if simultaneous else 0)
		assert_eq(host.actor_state(aim).hp(), 500)
		if not simultaneous:
			assert_eq(host.actor_state(victim).hp(), 500 - 3 * formula)
		host.stop()


func test_melee_chain_stays_on_original_and_ends_remaining_strikes_on_definitive_loss() -> void:
	for mode: StringName in [&"alive", &"dead", &"removed"]:
		var setup := _multi_trial_fixture(&"dagger", 25.0, 5 if mode == &"dead" else 500)
		if setup.is_empty():
			continue
		var host: SimulationHost = setup.host
		var source: ActorRef = setup.source
		var aim: ActorRef = setup.aim
		assert_eq(host.submit_attack(AttackIntent.create(1, source, aim, setup.active.action_id)), &"")
		var early := _until(host, 2)
		var first := _events_of(early, SimEvent.ATTACK_HIT)
		assert_eq(first.size(), 1)
		if not first.is_empty():
			assert_eq(first[0].tick, 2)
			assert_eq(first[0].impact_index, 0)
			assert_true(first[0].other_actor.equals(aim))
		if mode == &"removed":
			assert_true(host.remove_actor(aim))
		var substitute := _body(host, Vector2(24, 0))
		var later := _until(host, 8)
		var later_hits := _events_of(later, SimEvent.ATTACK_HIT)
		var misses := _events_of(later, SimEvent.ACTION_MISSED)
		assert_eq(host.actor_state(substitute).hp(), 500)
		assert_eq(_events_of(early, SimEvent.ACTOR_DIED).size(), 1 if mode == &"dead" else 0)
		assert_true(_events_of(later, SimEvent.ACTION_STARTED).is_empty())
		if mode == &"alive":
			assert_eq(later_hits.map(func(hit: SimEvent) -> int: return hit.impact_index), [1, 2])
			for hit: SimEvent in later_hits:
				assert_true(hit.other_actor.equals(aim))
			assert_true(misses.is_empty())
		else:
			assert_true(later_hits.is_empty())
			assert_eq(misses.size(), 1, "Report the lost original at the first next due strike, not phantom remaining hits.")
			if not misses.is_empty():
				assert_eq([misses[0].tick, misses[0].impact_index], [4, 1])
				assert_true(misses[0].other_actor.equals(aim))
				assert_has([IntentRejection.TARGET_DEAD, IntentRejection.TARGET_MISSING], misses[0].miss_reason)
		host.stop()


func test_frozen_salvo_host_projects_later_arrows_after_aim_dies_to_first_arrow() -> void:
	var setup := _multi_trial_fixture(&"slingshot", 9.0, 5, true)
	if setup.is_empty():
		return
	var host: SimulationHost = setup.host
	var source: ActorRef = setup.source
	var aim: ActorRef = setup.aim
	assert_eq(host.submit_attack(AttackIntent.create(1, source, aim, setup.active.action_id)), &"")
	var early := _until(host, 3)
	var first := _events_of(early, SimEvent.ATTACK_HIT)
	assert_eq(first.size(), 1)
	if not first.is_empty():
		assert_eq([first[0].tick, first[0].impact_index], [3, 0])
		assert_true(first[0].other_actor.equals(aim))
		assert_true(first[0].killed)
	assert_eq(_events_of(early, SimEvent.ACTOR_DIED).size(), 1)
	var on_path := _body(host, Vector2(60, 0))
	var off_path := _body(host, Vector2(0, 10))
	var later := _until(host, 22)
	var releases := _events_of(later, SimEvent.PROJECTILE_RELEASED)
	assert_eq(releases.map(func(shot: SimEvent) -> int: return shot.impact_index), [1, 2])
	assert_eq(releases.map(func(shot: SimEvent) -> int: return shot.tick), [4, 6])
	for shot: SimEvent in releases:
		assert_true(shot.other_actor.equals(aim), "No replacement aim identity.")
		assert_eq(shot.trajectory.get("endpoint"), Vector2(140, 0))
	var hits := _events_of(later, SimEvent.ATTACK_HIT)
	assert_eq(hits.map(func(hit: SimEvent) -> int: return hit.impact_index), [1, 2])
	for hit: SimEvent in hits:
		assert_true(hit.other_actor.equals(on_path), "The existing host damage event names the actual victim.")
	assert_true(_events_of(later, SimEvent.ACTION_STARTED).is_empty())
	assert_true(_events_of(later, SimEvent.ACTION_MISSED).is_empty())
	assert_eq(host.actor_state(off_path).hp(), 500)
	assert_eq(host.bookkeeping_sizes().typed_flights, 0)
	host.stop()
