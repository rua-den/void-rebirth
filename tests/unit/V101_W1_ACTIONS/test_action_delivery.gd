extends GutTest
## W1.04c exercises real scheduler releases through one damage/HP path.

func _actor(id: int, team: Combatant.Team, pos: Vector2, hp: int = 300, generation: int = 1) -> Combatant:
	var base := StatBlock.create(hp, 132, 32)
	base.magic_atk = 100
	base.magic_def = 15
	base.attack_speed = 10000
	base.cast_speed = 10000
	base.projectile_speed = 10000
	var profile := ClassStatProfile.create(&"fixture", &"w1", base, StatBlock.new())
	var rows: Array[TypedStatContribution] = []
	var diag := ValidationResult.new()
	var actor := Combatant.new()
	actor.state = ActorCombatState.create_v101(ActorRef.create(generation, id), profile, 1, rows, diag)
	actor.team = team
	actor.position = pos
	assert_true(diag.is_valid(), diag.summary())
	return actor


func _def(projectile: bool) -> ActionDef:
	var def := ActionDef.new()
	def.action_id = &"fixture_wand_normal" if projectile else &"fixture_sword_normal"
	def.origin_family_id = &"wand" if projectile else &"sword"
	def.cooldown_group = def.action_id
	def.range_units = 90.0 if projectile else 30.0
	def.windup_ticks = 12
	def.recovery_ticks = 18
	def.cooldown_ticks = 30
	def.cancel_windows = [Vector2i(5, 6), Vector2i(15, 16)]
	def.cancel_successors = [ActionDef.NO_SUCCESSOR]
	if projectile:
		def.delivery_kind = ActionDef.PROJECTILE
		def.damage_channel = DamageRequest.MAGIC
		def.speed_channel = StatRegistry.CAST_SPEED
		def.projectile_speed_units_s = 300.0
		def.projectile_hit_radius = 8.0
		def.projectile_expiry_ticks = 60
	return def


func _step(scheduler: ActionScheduler, delivery: ActionDelivery, actors: Dictionary, tick: int) -> Array[ActionImpact]:
	var diag := ValidationResult.new()
	var releases := scheduler.advance(tick, actors, diag)
	assert_true(diag.is_valid(), diag.summary())
	var hits := delivery.advance(tick, releases, actors, diag)
	assert_true(diag.is_valid(), diag.summary())
	return hits


func test_sword_contact_and_data_only_variant_damage() -> void:
	var a := _actor(1, Combatant.Team.PLAYER, Vector2.ZERO)
	var b := _actor(2, Combatant.Team.ENEMY, Vector2(30, 0))
	var actors := {1: a, 2: b}
	var scheduler := ActionScheduler.create(1, 9)
	var delivery := ActionDelivery.create(1, 9)
	scheduler.submit(a.actor(), b.actor(), _def(false))
	for tick: int in range(100, 112):
		assert_eq(_step(scheduler, delivery, actors, tick).size(), 0)
	assert_eq(b.state.hp(), 300)
	var hit := _step(scheduler, delivery, actors, 112)
	assert_eq(hit.size(), 1)
	assert_eq(hit[0].damage.damage, 100)
	assert_eq(hit[0].damage.applied, 100)
	assert_eq(b.state.hp(), 200)
	var variant := _def(false)
	variant.action_id = &"fixture_third_variant"
	variant.coefficient_bps = 15000
	variant.windup_ticks = 3
	scheduler.submit(a.actor(), b.actor(), variant)
	for tick: int in range(113, 133):
		assert_eq(_step(scheduler, delivery, actors, tick).size(), 0)
	hit = _step(scheduler, delivery, actors, 133)
	assert_eq(hit[0].action.definition.action_id, &"fixture_third_variant")
	assert_eq(hit[0].damage.damage, 166)
	assert_eq(b.state.hp(), 34)


func test_wand_flight_survives_cancel_and_caster_removal() -> void:
	var a := _actor(1, Combatant.Team.PLAYER, Vector2.ZERO)
	var b := _actor(2, Combatant.Team.ENEMY, Vector2(90, 0))
	var actors := {1: a, 2: b}
	var scheduler := ActionScheduler.create(1, 9)
	var delivery := ActionDelivery.create(1, 9)
	scheduler.submit(a.actor(), b.actor(), _def(true))
	for tick: int in range(100, 115):
		assert_eq(_step(scheduler, delivery, actors, tick).size(), 0)
	assert_eq(delivery.flight_count(), 1)
	assert_eq(scheduler.cancel(a.actor(), 115), &"")
	scheduler.forget_actor(a.actor())
	actors.erase(1)
	for tick: int in range(115, 130):
		assert_eq(_step(scheduler, delivery, actors, tick).size(), 0)
	assert_eq(b.state.hp(), 300)
	var hit := _step(scheduler, delivery, actors, 130)
	assert_eq(hit.size(), 1)
	assert_eq(hit[0].action.definition.origin_family_id, &"wand")
	assert_eq(hit[0].damage.damage, 85)
	assert_eq(b.state.hp(), 215)
	assert_eq(delivery.flight_count(), 0)
	assert_eq(_step(scheduler, delivery, actors, 131).size(), 0)


func test_projectile_miss_expiry_and_stale_target() -> void:
	for mode: int in range(3):
		var a := _actor(1, Combatant.Team.PLAYER, Vector2.ZERO)
		var b := _actor(2, Combatant.Team.ENEMY, Vector2(90, 0))
		var actors := {1: a, 2: b}
		var scheduler := ActionScheduler.create(1, 9)
		var delivery := ActionDelivery.create(1, 9)
		var def := _def(true)
		if mode == 1:
			def.projectile_expiry_ticks = 5
		scheduler.submit(a.actor(), b.actor(), def)
		for tick: int in range(100, 113):
			assert_eq(_step(scheduler, delivery, actors, tick).size(), 0)
		if mode == 0:
			b.position = Vector2(99, 0)
		elif mode == 2:
			actors[2] = _actor(2, Combatant.Team.ENEMY, Vector2(90, 0), 300, 2)
		var due: int = 117 if mode == 1 else 130
		for tick: int in range(113, due):
			assert_eq(_step(scheduler, delivery, actors, tick).size(), 0)
		var outcomes := _step(scheduler, delivery, actors, due)
		assert_eq(outcomes.size(), 1)
		assert_null(outcomes[0].damage)
		assert_eq(outcomes[0].miss_reason, [ActionDelivery.ENDPOINT_MISS, ActionDelivery.FLIGHT_EXPIRED, IntentRejection.TARGET_MISSING][mode])
		assert_eq(b.state.hp(), 300)
		assert_eq(delivery.flight_count(), 0)


func test_duplicate_release_and_tick_replay_do_not_double_hit() -> void:
	var a := _actor(1, Combatant.Team.PLAYER, Vector2.ZERO)
	var b := _actor(2, Combatant.Team.ENEMY, Vector2(30, 0))
	var actors := {1: a, 2: b}
	var scheduler := ActionScheduler.create(1, 9)
	var delivery := ActionDelivery.create(1, 9)
	scheduler.submit(a.actor(), b.actor(), _def(false))
	for tick: int in range(100, 112):
		_step(scheduler, delivery, actors, tick)
	var diag := ValidationResult.new()
	var releases := scheduler.advance(112, actors, diag)
	releases.append(releases[0].duplicate_instance())
	var hits := delivery.advance(112, releases, actors, diag)
	assert_eq(hits.size(), 1)
	assert_true(diag.has_code(ActionDelivery.DUPLICATE_RELEASE))
	assert_eq(b.state.hp(), 200)
	diag = ValidationResult.new()
	assert_eq(delivery.advance(112, releases, actors, diag).size(), 0)
	assert_true(diag.has_code(ActionScheduler.INVALID_TICK))
	diag = ValidationResult.new()
	assert_eq(delivery.advance(113, releases, actors, diag).size(), 0)
	assert_true(diag.has_code(ActionDelivery.INVALID_RELEASE))
	assert_eq(b.state.hp(), 200)


func test_simultaneous_lethal_contacts_preserve_mutual_kills() -> void:
	var a := _actor(1, Combatant.Team.PLAYER, Vector2.ZERO, 100)
	var b := _actor(2, Combatant.Team.ENEMY, Vector2(30, 0), 100)
	var actors := {2: b, 1: a}
	var scheduler := ActionScheduler.create(1, 9)
	var delivery := ActionDelivery.create(1, 9)
	scheduler.submit(b.actor(), a.actor(), _def(false))
	scheduler.submit(a.actor(), b.actor(), _def(false))
	for tick: int in range(100, 112):
		_step(scheduler, delivery, actors, tick)
	var hits := _step(scheduler, delivery, actors, 112)
	assert_eq(hits.size(), 2)
	assert_eq(hits[0].action.sequence, 1)
	assert_true(hits[0].damage.killed)
	assert_true(hits[1].damage.killed)
	assert_eq(a.state.hp(), 0)
	assert_eq(b.state.hp(), 0)
	var states: Array[ActorCombatState] = [a.state, b.state]
	assert_eq(ActorCombatState.resolve_deaths(states, 112, 1).size(), 2)
	assert_eq(ActorCombatState.resolve_deaths(states, 112, 3).size(), 0)


func test_cancel_before_release_and_attempt_scope() -> void:
	var a := _actor(1, Combatant.Team.PLAYER, Vector2.ZERO)
	var b := _actor(2, Combatant.Team.ENEMY, Vector2(30, 0))
	var actors := {1: a, 2: b}
	var scheduler := ActionScheduler.create(1, 9)
	var delivery := ActionDelivery.create(1, 9)
	scheduler.submit(a.actor(), b.actor(), _def(false))
	for tick: int in range(100, 105):
		_step(scheduler, delivery, actors, tick)
	assert_eq(scheduler.cancel(a.actor(), 105), &"")
	for tick: int in range(105, 113):
		assert_eq(_step(scheduler, delivery, actors, tick).size(), 0)
	assert_eq(b.state.hp(), 300)
	var other := ActionScheduler.create(1, 10)
	other.submit(a.actor(), b.actor(), _def(false))
	var diag := ValidationResult.new()
	var releases: Array[ActionInstance] = []
	for tick: int in range(101, 114):
		releases = other.advance(tick, actors, diag)
	assert_eq(releases.size(), 1)
	assert_eq(delivery.advance(113, releases, actors, diag).size(), 0)
	assert_true(diag.has_code(ActionDelivery.INVALID_RELEASE))
	assert_eq(b.state.hp(), 300)


func test_interleaved_sources_keep_independent_release_order_and_reject_retimed_replay() -> void:
	var a := _actor(1, Combatant.Team.PLAYER, Vector2.ZERO)
	var b := _actor(2, Combatant.Team.PLAYER, Vector2.ZERO)
	var target := _actor(3, Combatant.Team.ENEMY, Vector2(30, 0))
	var actors := {1: a, 2: b, 3: target}
	var scheduler := ActionScheduler.create(1, 9)
	var delivery := ActionDelivery.create(1, 9)
	assert_eq(scheduler.submit(a.actor(), target.actor(), _def(false)), &"")
	assert_true(_step(scheduler, delivery, actors, 100).is_empty())
	var fast := _def(false)
	fast.windup_ticks = 0
	assert_eq(scheduler.submit(b.actor(), target.actor(), fast), &"")
	var early := _step(scheduler, delivery, actors, 101)
	assert_eq(early.size(), 1)
	if early.size() != 1:
		return
	assert_eq(early[0].action.sequence, 2)
	assert_eq(early[0].action.source.actor_id, 2)
	var replay := early[0].action.duplicate_instance()
	replay.start_tick += 1
	replay.release_tick += 1
	replay.end_tick += 1
	var diag := ValidationResult.new()
	var releases := scheduler.advance(102, actors, diag)
	releases.append(replay)
	assert_true(delivery.advance(102, releases, actors, diag).is_empty())
	assert_true(diag.has_code(ActionDelivery.DUPLICATE_RELEASE))
	assert_eq(target.state.hp(), 200)
	for tick: int in range(103, 112):
		assert_true(_step(scheduler, delivery, actors, tick).is_empty())
	var late := _step(scheduler, delivery, actors, 112)
	assert_eq(late.size(), 1)
	if late.size() == 1:
		assert_eq(late[0].action.sequence, 1)
		assert_eq(late[0].action.source.actor_id, 1)
	assert_eq(target.state.hp(), 100)


func test_retired_and_stale_releases_cannot_recreate_history_or_replace_live_flight() -> void:
	var caster := _actor(1, Combatant.Team.PLAYER, Vector2.ZERO)
	var target := _actor(2, Combatant.Team.ENEMY, Vector2(90, 0))
	var sword := _actor(3, Combatant.Team.PLAYER, Vector2(60, 0))
	var actors := {1: caster, 2: target, 3: sword}
	var scheduler := ActionScheduler.create(1, 9)
	var delivery := ActionDelivery.create(1, 9)
	assert_eq(scheduler.submit(caster.actor(), target.actor(), _def(true)), &"")
	for tick: int in range(100, 112):
		assert_true(_step(scheduler, delivery, actors, tick).is_empty())
	var diag := ValidationResult.new()
	var released := scheduler.advance(112, actors, diag)
	assert_eq(released.size(), 1)
	if released.size() != 1:
		return
	var launched := released[0]
	assert_true(delivery.advance(112, released, actors, diag).is_empty())
	assert_true(diag.is_valid(), diag.summary())
	assert_eq(delivery.retained_source_count(), 1)

	scheduler.forget_actor(caster.actor())
	actors.erase(1)
	delivery.forget_source(caster.actor())
	assert_eq(delivery.retained_source_count(), 0)
	assert_eq(delivery.flight_count(), 1)

	var impossible := launched.duplicate_instance()
	impossible.sequence += 100
	impossible.start_tick += 1
	impossible.release_tick += 1
	impossible.end_tick += 1
	released = scheduler.advance(113, actors, diag)
	released.append(impossible)
	var stale_source := delivery.advance(113, released, actors, diag)
	assert_eq(stale_source.size(), 1)
	if not stale_source.is_empty():
		assert_eq(stale_source[0].miss_reason, IntentRejection.ACTOR_DEAD)
	assert_eq(delivery.retained_source_count(), 0)
	assert_true(diag.is_valid(), diag.summary())

	var instant := _def(false)
	instant.windup_ticks = 0
	assert_eq(scheduler.submit(sword.actor(), target.actor(), instant), &"")
	released = scheduler.advance(114, actors, diag)
	assert_eq(released.size(), 1)
	if released.size() != 1:
		return
	released[0].sequence = launched.sequence
	impossible.release_tick = 114
	impossible.source = ActorRef.create(2, 1)
	released.append(impossible)
	assert_true(delivery.advance(114, released, actors, diag).is_empty())
	assert_true(diag.has_code(ActionDelivery.DUPLICATE_RELEASE), diag.summary())
	assert_true(diag.has_code(ActionDelivery.INVALID_RELEASE), diag.summary())
	assert_eq(delivery.retained_source_count(), 0)
	assert_eq(delivery.flight_count(), 1)
	for tick: int in range(115, 130):
		assert_true(_step(scheduler, delivery, actors, tick).is_empty())
	# A due flight frees a capacity slot, but its sequence remains reserved
	# until the existing tick's complete batch has been assembled.
	var fourth := _actor(4, Combatant.Team.PLAYER, Vector2(60, 0))
	actors[4] = fourth
	assert_eq(scheduler.submit(fourth.actor(), target.actor(), instant), &"")
	diag = ValidationResult.new()
	released = scheduler.advance(130, actors, diag)
	assert_eq(released.size(), 1)
	if released.size() == 1:
		released[0].sequence = launched.sequence
	var impact := delivery.advance(130, released, actors, diag)
	assert_true(diag.has_code(ActionDelivery.DUPLICATE_RELEASE), diag.summary())
	assert_eq(impact.size(), 1)
	if not impact.is_empty():
		assert_eq(impact[0].action.source.actor_id, 1)
		assert_eq(impact[0].damage.applied, 85)
	assert_eq(target.state.hp(), 215)
	assert_eq(delivery.flight_count(), 0)
	assert_eq(delivery.retained_source_count(), 0)
