extends GutTest
## Exact authored reach/timing witness for the generic policy through the typed
## simulation host. The coefficient is synthetic, not production Dagger data.

const ATTEMPT: int = 87
const ACTIVE_ID: StringName = &"fixture_locked_sequence"
const ACTIVE_LANE: StringName = &"fixture_active_cd"


func _active(strict: bool = true, legacy: bool = false) -> ActionDef:
	var def := ActionDef.new()
	def.origin_family_id = &"fixture_blade"
	def.category = ActionDef.WEAPON_ACTIVE
	def.action_id = ACTIVE_ID
	def.cooldown_group = ACTIVE_LANE
	def.range_units = 35.0
	def.windup_ticks = 8
	def.recovery_ticks = 20
	def.impact_offsets = [8, 13, 18]
	def.coefficient_bps = 11000
	def.cooldown_ticks = 240
	def.stop_on_lost_target = legacy
	def.stop_on_invalid_original_target = strict
	return def


func _spawn(host: SimulationHost, team: Combatant.Team, pos: Vector2, hp: int,
		active: ActionDef = null) -> ActorRef:
	var stats := StatBlock.create(hp, 132, 32)
	stats.attack_speed = StatRegistry.BPS
	stats.cast_speed = StatRegistry.BPS
	stats.projectile_speed = StatRegistry.BPS
	stats.move_speed = 60.0 # One unit per fixed step for the post-movement range test.
	var ordinary := ActionDef.new()
	ordinary.origin_family_id = &"fixture_blade"
	ordinary.action_id = &"fixture_normal"
	ordinary.cooldown_group = &"fixture_normal_cd"
	ordinary.range_units = 35.0
	var seed := ActorSpawn.new()
	seed.profile = ClassStatProfile.create(&"fixture", &"w1", stats, StatBlock.new())
	seed.definition_id = &"fixture"
	seed.team = team
	seed.position = pos
	seed.radius = 5.0 # Typed reach is center-based, not expanded by that radius.
	seed.action_definitions = [ordinary]
	seed.normal_action_id = ordinary.action_id
	if active != null:
		seed.action_definitions.append(active)
	var diag := ValidationResult.new()
	var actor := host.register_actor(seed, diag)
	assert_true(diag.is_valid(), diag.summary())
	assert_not_null(actor)
	return actor


func _setup(strict: bool = true, legacy: bool = false, hp: int = 500, distance: float = 34.0) -> Dictionary:
	var diag := ValidationResult.new()
	var host := SimulationHost.new()
	assert_true(host.start(1, diag, ATTEMPT, &"char_1", true))
	var action := _active(strict, legacy)
	var source := _spawn(host, Combatant.Team.PLAYER, Vector2.ZERO, 500, action)
	var target := _spawn(host, Combatant.Team.ENEMY, Vector2(distance, 0), hp)
	var decoy := _spawn(host, Combatant.Team.ENEMY, Vector2(10, 0), 500)
	# Spawn owns a detached validated definition; scene/authored source mutation must not matter.
	action.stop_on_invalid_original_target = not strict
	assert_eq(host.submit_attack(AttackIntent.create(1, source, target, ACTIVE_ID)), &"")
	return {"host": host, "source": source, "target": target, "decoy": decoy}


func _through(host: SimulationHost, tick: int) -> Array[SimEvent]:
	var events: Array[SimEvent] = []
	while host.tick() <= tick:
		var result := host.step()
		assert_true(result.ran)
		assert_true(result.rejections.is_empty())
		events.append_array(result.events)
	return events


func _events_of(events: Array[SimEvent], kind: StringName) -> Array[SimEvent]:
	return events.filter(func(event: SimEvent) -> bool: return event.type == kind)


func _position(host: SimulationHost, ref: ActorRef) -> Vector2:
	for entry: CombatantSnapshot in host.snapshot().actors:
		if entry.actor.actor.equals(ref):
			return entry.actor.position
	return Vector2.INF


func test_strict_policy_validates_only_sequential_melee_and_copies_opt_in() -> void:
	var def := _active()
	assert_true(def.validate().is_valid())
	assert_true(def.duplicate_def().stop_on_invalid_original_target)
	def.stop_on_lost_target = true
	assert_false(def.validate().is_valid(), "The legacy policy must not be combined with the strict policy.")
	def = _active()
	def.impact_offsets.clear()
	assert_false(def.validate().is_valid(), "A single strike has no remaining releases to stop.")
	def = _active()
	def.delivery_kind = ActionDef.INSTANT
	assert_false(def.validate().is_valid(), "This policy belongs to sequential melee.")
	def = _active()
	def.delivery_kind = ActionDef.PROJECTILE
	def.projectile_collision = ActionDef.FIRST_ELIGIBLE_CONTACT
	def.projectile_speed_units_s = 420.0
	def.projectile_travel_limit_units = 280.0
	def.projectile_hit_radius = 3.0
	def.projectile_expiry_ticks = 81
	def.freeze_projectile_heading = true
	assert_false(def.validate().is_valid(), "Frozen projectile continuation remains a separate mechanic.")
	def.stop_on_invalid_original_target = false
	assert_true(def.validate().is_valid())


func test_strict_sequence_stops_when_aim_exits_reach_during_due_step_and_does_not_retarget_or_refund() -> void:
	var run := _setup()
	var host: SimulationHost = run.host
	var source: ActorRef = run.source
	var target: ActorRef = run.target
	assert_eq(_through(host, 7).size(), 1)
	assert_eq(host.submit_move(MoveIntent.toward_point(1, target, Vector2(35, 0), 0.0)), &"")
	var first := _events_of(_through(host, 8), SimEvent.ATTACK_HIT)
	assert_eq(_position(host, target), Vector2(35, 0))
	assert_eq(first.size(), 1, "The exact 35-unit edge is inclusive.")
	if not first.is_empty():
		assert_eq([first[0].attempt_id, first[0].tick, first[0].impact_index, first[0].action_sequence],
			[ATTEMPT, 8, 0, 1])
		assert_eq(first[0].end_tick, 28)
		assert_eq(first[0].applied_damage, 113)
	var hp_after_first := host.actor_state(target).hp()
	_through(host, 12)
	assert_eq(host.submit_move(MoveIntent.toward_point(2, target, Vector2(36, 0), 0.0)), &"")
	var missed := _events_of(_through(host, 13), SimEvent.ACTION_MISSED)
	assert_eq(_position(host, target), Vector2(36, 0))
	assert_eq(missed.size(), 1)
	if not missed.is_empty():
		assert_eq([missed[0].attempt_id, missed[0].tick, missed[0].impact_index, missed[0].action_sequence],
			[ATTEMPT, 13, 1, 1])
		assert_eq(missed[0].miss_reason, IntentRejection.OUT_OF_REACH)
		assert_eq(missed[0].end_tick, 28, "Losing the target never changes recovery.")
		assert_true(missed[0].other_actor.equals(target))
	assert_eq(host.submit_move(MoveIntent.toward_point(3, target, Vector2(35, 0), 0.0)), &"")
	assert_true(_through(host, 28).is_empty(), "Returning before ordinal 2 cannot resurrect an ended sequence.")
	assert_eq(host.actor_state(target).hp(), hp_after_first)
	assert_eq(host.actor_state(run.decoy).hp(), 500)
	assert_eq(host.submit_attack(AttackIntent.create(2, source, target, ACTIVE_ID)), &"")
	var blocked := host.step()
	assert_true(blocked.events.is_empty())
	assert_eq(blocked.rejections.size(), 1)
	if not blocked.rejections.is_empty():
		assert_true(blocked.rejections[0].diagnostics.has_code(IntentRejection.ON_COOLDOWN))
	assert_true(_through(host, 239).is_empty())
	assert_eq(host.submit_attack(AttackIntent.create(3, source, target, ACTIVE_ID)), &"")
	var accepted := _events_of(_through(host, 240), SimEvent.ACTION_STARTED)
	assert_eq(accepted.size(), 1)
	if not accepted.is_empty():
		assert_eq([accepted[0].tick, accepted[0].action_sequence], [240, 2])
	host.stop()


func test_existing_melee_policies_still_resume_after_range_only_miss() -> void:
	for legacy: bool in [false, true]:
		var run := _setup(false, legacy, 500, 35.0)
		var host: SimulationHost = run.host
		var target: ActorRef = run.target
		var a := _events_of(_through(host, 12), SimEvent.ATTACK_HIT)
		assert_eq(a.size(), 1)
		assert_eq(host.submit_move(MoveIntent.toward_point(1, target, Vector2(36, 0), 0.0)), &"")
		var missed := _events_of(_through(host, 13), SimEvent.ACTION_MISSED)
		assert_eq(missed.size(), 1)
		assert_eq(host.submit_move(MoveIntent.toward_point(2, target, Vector2(35, 0), 0.0)), &"")
		var b := _events_of(_through(host, 28), SimEvent.ATTACK_HIT)
		assert_eq(b.size(), 1)
		if not b.is_empty():
			assert_eq([b[0].tick, b[0].impact_index], [18, 2])
			assert_true(b[0].other_actor.equals(target))
		assert_eq(host.actor_state(target).hp(), 274)
		assert_eq(host.actor_state(run.decoy).hp(), 500)
		host.stop()


func test_strict_sequence_uses_only_due_strike_validation_and_each_current_defense() -> void:
	var run := _setup(true, false, 500, 35.0)
	var host: SimulationHost = run.host
	var target: ActorRef = run.target
	var first := _events_of(_through(host, 8), SimEvent.ATTACK_HIT)
	assert_eq(first.size(), 1)
	assert_eq(host.submit_move(MoveIntent.toward_point(1, target, Vector2(36, 0), 0.0)), &"")
	assert_true(_through(host, 10).is_empty(), "No off-tick stop while the target is temporarily outside range.")
	assert_eq(_position(host, target), Vector2(36, 0))
	assert_eq(host.submit_move(MoveIntent.toward_point(2, target, Vector2(35, 0), 0.0)), &"")
	assert_true(_through(host, 12).is_empty())
	assert_eq(_position(host, target), Vector2(35, 0))
	assert_eq(host.queue_stat_change_v101(target, 1, [
		TypedStatContribution.create(&"fixture_guard_on", StatRegistry.PHYSICAL_DEF, StatRegistry.FLAT, 44)]), &"")
	var second := _events_of(_through(host, 13), SimEvent.ATTACK_HIT)
	assert_eq(host.actor_state(target).final_stats().physical_def, 76)
	assert_eq(host.queue_stat_change_v101(target, 1, []), &"")
	var third := _events_of(_through(host, 28), SimEvent.ATTACK_HIT)
	assert_eq(host.actor_state(target).final_stats().physical_def, 32)
	assert_eq(second.size(), 1)
	assert_eq(third.size(), 1)
	if not second.is_empty() and not third.is_empty():
		assert_eq([second[0].tick, second[0].impact_index, second[0].applied_damage], [13, 1, 69])
		assert_eq([third[0].tick, third[0].impact_index, third[0].applied_damage], [18, 2, 113])
	assert_eq(host.actor_state(target).hp(), 205)
	assert_eq(host.actor_state(run.decoy).hp(), 500)
	host.stop()


func test_strict_sequence_stops_after_original_dies_or_is_removed_without_reacquisition() -> void:
	for mode: StringName in [&"original_killed", &"removed", &"dead_at_due"]:
		var starting_hp := 50 if mode == &"original_killed" else (114 if mode == &"dead_at_due" else 500)
		var run := _setup(true, false, starting_hp)
		var host: SimulationHost = run.host
		var target: ActorRef = run.target
		var hits := _events_of(_through(host, 8), SimEvent.ATTACK_HIT)
		assert_eq(hits.size(), 1)
		if not hits.is_empty():
			assert_eq(hits[0].killed, mode == &"original_killed")
		if mode == &"removed":
			assert_true(host.remove_actor(target))
		var replacement := _spawn(host, Combatant.Team.ENEMY, Vector2(34, 0), 500)
		assert_ne(replacement.actor_id, target.actor_id)
		if mode == &"dead_at_due":
			_through(host, 12)
			# Put a dead target in the real host's next validation snapshot.
			# Prior-tick death is already retired by that same host (above).
			var source: ActorRef = run.source
			var request := DamageRequest.create_v101(source, target, host.actor_state(source).final_stats(),
				DamageRequest.PHYSICAL, StatRegistry.BPS)
			var damage := host.actor_state(target).apply_damage(request)
			assert_true(damage.accepted)
			assert_true(damage.killed)
		var rest := _through(host, 28)
		var miss := _events_of(rest, SimEvent.ACTION_MISSED)
		assert_eq(miss.size(), 1)
		if not miss.is_empty():
			assert_eq([miss[0].tick, miss[0].impact_index], [13, 1])
			assert_true(miss[0].other_actor.equals(target))
			assert_eq(miss[0].miss_reason, IntentRejection.TARGET_DEAD if mode == &"dead_at_due" else IntentRejection.TARGET_MISSING)
		assert_true(_events_of(rest, SimEvent.ATTACK_HIT).is_empty())
		assert_eq(host.actor_state(replacement).hp(), 500)
		assert_eq(host.actor_state(run.decoy).hp(), 500)
		host.stop()


func test_stale_generation_reusing_the_aim_id_cannot_keep_the_sequence_alive() -> void:
	# The real host never inserts this invalid lookup; exercise the scheduler's
	# typed identity guard explicitly without weakening the host invariant.
	var diag := ValidationResult.new()
	var base := StatBlock.create(500, 132, 32)
	base.attack_speed = StatRegistry.BPS
	base.cast_speed = StatRegistry.BPS
	base.projectile_speed = StatRegistry.BPS
	var profile := ClassStatProfile.create(&"fixture", &"w1", base, StatBlock.new())
	var source := Combatant.new()
	source.team = Combatant.Team.PLAYER
	source.state = ActorCombatState.create_v101(ActorRef.create(1, 1), profile, 1, [], diag)
	var original := Combatant.new()
	original.position = Vector2(30, 0)
	original.state = ActorCombatState.create_v101(ActorRef.create(1, 2), profile, 1, [], diag)
	var stale := Combatant.new()
	stale.position = Vector2(30, 0)
	stale.state = ActorCombatState.create_v101(ActorRef.create(2, 2), profile, 1, [], diag)
	assert_true(diag.is_valid(), diag.summary())
	var actors := {1: source, 2: original}
	var scheduler := ActionScheduler.create(1, ATTEMPT)
	assert_eq(scheduler.submit(source.actor(), original.actor(), _active()), &"")
	var released: Array[ActionInstance] = []
	var missed: Array[ActionImpact] = []
	for tick: int in range(19):
		if tick == 13:
			actors[2] = stale
		elif tick == 14:
			actors[2] = original
		released.append_array(scheduler.advance(tick, actors, diag))
		missed.append_array(scheduler.take_missed())
	assert_true(diag.is_valid(), diag.summary())
	assert_eq(released.map(func(shot: ActionInstance) -> int: return shot.impact_index), [0])
	assert_eq(missed.size(), 1)
	if not missed.is_empty():
		assert_eq(missed[0].miss_reason, IntentRejection.TARGET_MISSING)
		assert_eq([missed[0].tick, missed[0].action.impact_index], [13, 1])
		assert_true(missed[0].action.target.equals(original.actor()))
