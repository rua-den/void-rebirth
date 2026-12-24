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
		def.projectile_collision = ActionDef.FIXED_ENDPOINT
		def.projectile_hit_radius = 8.0
		def.projectile_expiry_ticks = 60
	return def

func _area_def(with_zone: bool = true) -> ActionDef:
	var def := ActionDef.new()
	def.action_id = &"fixture_area_delivery"
	def.origin_family_id = &"sword"
	def.cooldown_group = def.action_id
	def.delivery_kind = ActionDef.INSTANT
	def.range_units = 90.0
	def.windup_ticks = 30
	def.recovery_ticks = 1
	def.coefficient_bps = 10000
	def.area_shape = ImpactShape.circle(Vector2.ZERO, 20.0)
	def.area_max_targets = 2
	if with_zone:
		def.area_zone_duration_ticks = 60
		def.area_zone_pulse_interval_ticks = 30
		def.area_zone_coefficient_bps = 1000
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


func test_area_zone_is_detached_from_release_alias_after_primary_admission() -> void:
	var a := _actor(1, Combatant.Team.PLAYER, Vector2.ZERO)
	var b := _actor(2, Combatant.Team.ENEMY, Vector2(30, 0), 500)
	var actors := {1: a, 2: b}
	var scheduler := ActionScheduler.create(1, 9)
	var delivery := ActionDelivery.create(1, 9)
	scheduler.submit(a.actor(), b.actor(), _area_def())
	for tick: int in range(100, 130):
		assert_eq(_step(scheduler, delivery, actors, tick).size(), 0)
	var diag := ValidationResult.new()
	var releases := scheduler.advance(130, actors, diag)
	assert_true(diag.is_valid(), diag.summary())
	var impacts := delivery.advance(130, releases, actors, diag)
	assert_true(diag.is_valid(), diag.summary())
	assert_eq(impacts.size(), 1)
	assert_eq(b.state.hp(), 400)
	releases[0].area_zone.cancel()
	assert_eq(_step(scheduler, delivery, actors, 131).size(), 0)
	for tick: int in range(132, 160):
		assert_eq(_step(scheduler, delivery, actors, tick).size(), 0)
	assert_eq(_step(scheduler, delivery, actors, 160).size(), 1)
	assert_eq(b.state.hp(), 399)


func test_preconsumed_area_impact_does_not_admit_a_future_zone() -> void:
	var a := _actor(1, Combatant.Team.PLAYER, Vector2.ZERO)
	var b := _actor(2, Combatant.Team.ENEMY, Vector2(30, 0), 500)
	var actors := {1: a, 2: b}
	var scheduler := ActionScheduler.create(1, 9)
	var delivery := ActionDelivery.create(1, 9)
	scheduler.submit(a.actor(), b.actor(), _area_def())
	for tick: int in range(100, 130):
		assert_eq(_step(scheduler, delivery, actors, tick).size(), 0)
	var diag := ValidationResult.new()
	var releases := scheduler.advance(130, actors, diag)
	assert_true(diag.is_valid(), diag.summary())
	assert_eq(releases.size(), 1)
	assert_true(releases[0].area_telegraph.impact_is_due_once(130))
	assert_eq(delivery.advance(130, releases, actors, diag).size(), 0)
	assert_true(diag.is_valid(), diag.summary())
	for tick: int in range(131, 161):
		assert_eq(_step(scheduler, delivery, actors, tick).size(), 0)
	assert_eq(b.state.hp(), 500)


func test_area_release_rejects_substituted_zone_schedule() -> void:
	var a := _actor(1, Combatant.Team.PLAYER, Vector2.ZERO)
	var b := _actor(2, Combatant.Team.ENEMY, Vector2(30, 0), 500)
	var actors := {1: a, 2: b}
	var scheduler := ActionScheduler.create(1, 9)
	var delivery := ActionDelivery.create(1, 9)
	scheduler.submit(a.actor(), b.actor(), _area_def())
	for tick: int in range(100, 130):
		assert_eq(_step(scheduler, delivery, actors, tick).size(), 0)
	var diag := ValidationResult.new()
	var releases := scheduler.advance(130, actors, diag)
	assert_true(diag.is_valid(), diag.summary())
	releases[0].area_zone = GroundZone.create(&"substituted", releases[0].area_telegraph.get_shape(), releases[0].source, 9, 130, 60, 30)
	assert_eq(delivery.advance(130, releases, actors, diag).size(), 0)
	assert_true(diag.has_code(ActionDelivery.INVALID_RELEASE))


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


func test_default_straight_projectile_sweeps_only_its_selected_target_between_ticks() -> void:
	for policy: StringName in [&"", ActionDef.SWEPT_SELECTED_TARGET, ActionDef.FIXED_ENDPOINT]:
		var source := _actor(1, Combatant.Team.PLAYER, Vector2.ZERO)
		var target := _actor(2, Combatant.Team.ENEMY, Vector2(90, 0))
		var bystander := _actor(3, Combatant.Team.ENEMY, Vector2(20, 0))
		var actors := {1: source, 2: target, 3: bystander}
		var scheduler := ActionScheduler.create(1, 9)
		var delivery := ActionDelivery.create(1, 9)
		# No authored Wand/runtime identity drives the shared policy.
		var def := _def(true)
		def.action_id = &"fixture_bolt"
		def.origin_family_id = &"fixture_ranged"
		def.projectile_collision = policy
		assert_eq(def.duplicate_def().projectile_collision, policy)
		assert_eq(def.sweeps_selected_target(), policy != ActionDef.FIXED_ENDPOINT)
		scheduler.submit(source.actor(), target.actor(), def)
		for tick in range(100, 126):
			assert_true(_step(scheduler, delivery, actors, tick).is_empty())
		assert_eq(bystander.state.hp(), 300, "Crossing a bystander never changes the locked target or damages the bystander.")
		# The two actors are each more than 8 units apart at both tick endpoints,
		# but their simultaneous relative segment crosses inside the hit radius.
		target.position = Vector2(75, -12)
		assert_true(_step(scheduler, delivery, actors, 126).is_empty())
		target.position = Vector2(75, 12)
		var crossing := _step(scheduler, delivery, actors, 127)
		if policy == ActionDef.FIXED_ENDPOINT:
			assert_true(crossing.is_empty(), "Explicit fixed-point flight never hits en route.")
			assert_true(_step(scheduler, delivery, actors, 128).is_empty())
			assert_true(_step(scheduler, delivery, actors, 129).is_empty())
			var landed := _step(scheduler, delivery, actors, 130)
			assert_eq(landed.size(), 1)
			if not landed.is_empty():
				assert_eq(landed[0].miss_reason, ActionDelivery.ENDPOINT_MISS)
			assert_eq(target.state.hp(), 300)
		else:
			assert_eq(crossing.size(), 1)
			if not crossing.is_empty():
				assert_eq(crossing[0].action.definition.origin_family_id, &"fixture_ranged")
				assert_eq(crossing[0].damage.applied, 85)
				assert_true(crossing[0].action.target.equals(target.actor()))
			assert_eq(target.state.hp(), 215)
			for tick in range(128, 132):
				assert_true(_step(scheduler, delivery, actors, tick).is_empty(), "No second impact at the old endpoint.")
		assert_eq(bystander.state.hp(), 300)
		assert_eq(delivery.flight_count(), 0)


func test_swept_projectile_checks_expiry_edge_but_never_after_it() -> void:
	for final_x: float in [33.0, 33.01]:
		var source := _actor(1, Combatant.Team.PLAYER, Vector2.ZERO)
		var target := _actor(2, Combatant.Team.ENEMY, Vector2(90, 0))
		var actors := {1: source, 2: target}
		var scheduler := ActionScheduler.create(1, 9)
		var delivery := ActionDelivery.create(1, 9)
		var def := _def(true)
		def.projectile_collision = &""
		def.projectile_expiry_ticks = 5
		scheduler.submit(source.actor(), target.actor(), def)
		for tick in range(100, 117):
			assert_true(_step(scheduler, delivery, actors, tick).is_empty())
		target.position.x = final_x
		var terminal := _step(scheduler, delivery, actors, 117)
		assert_eq(terminal.size(), 1)
		if not terminal.is_empty():
			assert_eq(terminal[0].miss_reason, &"" if final_x == 33.0 else ActionDelivery.FLIGHT_EXPIRED)
		assert_eq(target.state.hp(), 215 if final_x == 33.0 else 300)
		target.position.x = 25.0
		assert_true(_step(scheduler, delivery, actors, 118).is_empty(), "There is no post-expiry catch-up hit.")
		assert_eq(delivery.flight_count(), 0)


func test_swept_projectile_requires_a_future_tick_and_rejects_stale_target_identity() -> void:
	for stale: bool in [false, true]:
		var source := _actor(1, Combatant.Team.PLAYER, Vector2.ZERO)
		var target := _actor(2, Combatant.Team.ENEMY, Vector2.ZERO)
		var actors := {1: source, 2: target}
		var scheduler := ActionScheduler.create(1, 9)
		var delivery := ActionDelivery.create(1, 9)
		var def := _def(true)
		def.projectile_collision = &""
		scheduler.submit(source.actor(), target.actor(), def)
		for tick in range(100, 113):
			assert_true(_step(scheduler, delivery, actors, tick).is_empty(), "Even a point-blank shot is admitted first.")
		assert_eq(delivery.flight_count(), 1)
		var replacement: Combatant
		if stale:
			replacement = _actor(2, Combatant.Team.ENEMY, Vector2.ZERO, 300, 2)
			actors[2] = replacement
		var terminal := _step(scheduler, delivery, actors, 113)
		assert_eq(terminal.size(), 1)
		if not terminal.is_empty():
			assert_eq(terminal[0].miss_reason, IntentRejection.TARGET_MISSING if stale else &"")
		assert_eq(target.state.hp(), 300 if stale else 215)
		if stale:
			assert_eq(replacement.state.hp(), 300)
		assert_eq(delivery.flight_count(), 0)


func test_contact_policy_validation_rejects_unknown_mode_or_non_projectiles() -> void:
	var definition := _def(true)
	definition.projectile_collision = &"arbitrary"
	assert_true(definition.validate().has_code(ValidationResult.CODE_UNKNOWN_KIND))
	definition = _def(true)
	definition.projectile_guidance = &"arbitrary"
	assert_true(definition.validate().has_code(ValidationResult.CODE_UNKNOWN_KIND))
	definition.projectile_guidance = ActionDef.TRACK_LOCKED_TARGET
	assert_true(definition.validate().has_code(ValidationResult.CODE_UNKNOWN_KIND), "Fixed-point and tracked modes cannot be combined.")
	definition = _def(false)
	assert_true(definition.validate().is_valid())
	definition.projectile_collision = ActionDef.SWEPT_SELECTED_TARGET
	assert_false(definition.validate().is_valid())


func test_generic_locked_projectile_follows_only_its_original_target_after_initial_estimate() -> void:
	var source := _actor(1, Combatant.Team.PLAYER, Vector2.ZERO)
	var original := _actor(2, Combatant.Team.ENEMY, Vector2(90, 0))
	var decoy := _actor(3, Combatant.Team.ENEMY, Vector2(20, 18))
	var actors := {1: source, 2: original, 3: decoy}
	var scheduler := ActionScheduler.create(1, 9)
	var delivery := ActionDelivery.create(1, 9)
	var def := _def(true)
	def.action_id = &"fixture_tracking_bolt"
	def.origin_family_id = &"fixture_ranged"
	def.projectile_collision = &""
	def.projectile_guidance = ActionDef.TRACK_LOCKED_TARGET
	assert_eq(def.duplicate_def().projectile_guidance, ActionDef.TRACK_LOCKED_TARGET)
	assert_true(def.validate().is_valid())
	scheduler.submit(source.actor(), original.actor(), def)
	for tick in range(100, 113):
		assert_true(_step(scheduler, delivery, actors, tick).is_empty())
	assert_eq(delivery.guided_segments()[1], PackedVector2Array([Vector2.ZERO, Vector2.ZERO]))
	def.projectile_guidance = &""  # Cannot rewrite the detached admitted flight.
	original.position = Vector2(100, 90)
	actors.erase(1)
	scheduler.forget_actor(source.actor())
	var previous := Vector2.ZERO
	for tick in range(113, 138):
		assert_true(_step(scheduler, delivery, actors, tick).is_empty())
		var segments := delivery.guided_segments()
		assert_true(segments.is_read_only())
		var segment := segments[1]
		assert_eq(segment[0], previous)
		assert_almost_eq(segment[0].distance_to(segment[1]), 5.0, 0.001)
		assert_gt(segment[1].y, 0.0, "Authoritative bolt turns away from the old y=0 aim.")
		previous = segment[1]
		segment[1] = Vector2.ZERO
		assert_eq(delivery.guided_segments()[1][1], previous, "A render observer cannot change the live path.")
	assert_eq(original.state.hp(), 300)
	assert_eq(decoy.state.hp(), 300)
	var hit := _step(scheduler, delivery, actors, 138)
	assert_eq(hit.size(), 1, "Contact can occur after the forecast t130, within the same hard lifetime.")
	if not hit.is_empty():
		assert_eq(hit[0].damage.applied, 85)
		assert_eq(hit[0].swept_target_center, original.position)
		assert_eq(hit[0].action.definition.origin_family_id, &"fixture_ranged")
		assert_true(hit[0].action.target.equals(original.actor()))
	assert_eq(original.state.hp(), 215)
	assert_eq(decoy.state.hp(), 300)
	assert_true(delivery.guided_segments().is_empty())
	assert_true(_step(scheduler, delivery, actors, 139).is_empty())


func test_guided_last_interval_can_hit_but_receding_or_gone_target_cannot_retarget() -> void:
	for mode: StringName in [&"last_contact", &"expire", &"missing"]:
		var source := _actor(1, Combatant.Team.PLAYER, Vector2.ZERO)
		var original := _actor(2, Combatant.Team.ENEMY, Vector2(90, 0))
		var decoy := _actor(3, Combatant.Team.ENEMY, Vector2(5, 0))
		var actors := {1: source, 2: original, 3: decoy}
		var scheduler := ActionScheduler.create(1, 9)
		var delivery := ActionDelivery.create(1, 9)
		var def := _def(true)
		def.projectile_collision = &""
		def.projectile_guidance = ActionDef.TRACK_LOCKED_TARGET
		def.projectile_expiry_ticks = 5
		scheduler.submit(source.actor(), original.actor(), def)
		for tick in range(100, 113):
			assert_true(_step(scheduler, delivery, actors, tick).is_empty())
		var terminal_tick := 113 if mode == &"missing" else 117
		if mode == &"missing":
			actors.erase(2)
		for tick in range(113, terminal_tick):
			assert_true(_step(scheduler, delivery, actors, tick).is_empty())
		original.position.x = 33.0 if mode == &"last_contact" else 150.0
		var end := _step(scheduler, delivery, actors, terminal_tick)
		assert_eq(end.size(), 1)
		if not end.is_empty():
			var reason := &"" if mode == &"last_contact" else (IntentRejection.TARGET_MISSING if mode == &"missing" else ActionDelivery.FLIGHT_EXPIRED)
			assert_eq(end[0].miss_reason, reason)
			assert_true(end[0].action.target.equals(original.actor()))
		assert_eq(original.state.hp(), 215 if mode == &"last_contact" else 300)
		assert_eq(decoy.state.hp(), 300)
		assert_eq(delivery.flight_count(), 0)
		actors[2] = original
		original.position.x = 25.0
		assert_true(_step(scheduler, delivery, actors, terminal_tick + 1).is_empty())


func _multi_melee_fixture() -> ActionDef:
	var action := _def(false)
	action.action_id = &"synthetic_chain"
	action.cooldown_group = &"synthetic_chain"
	action.category = ActionDef.WEAPON_ACTIVE
	action.windup_ticks = 2
	action.recovery_ticks = 4
	action.cancel_windows.clear()
	action.cancel_successors.clear()
	action.impact_offsets = [2, 4, 6]
	return action


func test_multi_plan_rejects_invalid_authored_and_scaled_offsets_before_any_cast_spend() -> void:
	for bad: Array in [[2], [2, 2], [2, 1], [2, 7], [3, 4], [2, 9223372036854775807]]:
		var malformed := _multi_melee_fixture()
		malformed.impact_offsets.assign(bad)
		assert_false(malformed.validate().is_valid(), str(bad))
	# V101-D52: the count alone is out of bounds; the timing allows every offset.
	var bounded := _multi_melee_fixture()
	bounded.recovery_ticks = ActionDef.MAX_IMPACTS
	bounded.impact_offsets.assign(range(2, 2 + ActionDef.MAX_IMPACTS))
	assert_true(bounded.validate().is_valid(), "exactly the largest plan")
	bounded.impact_offsets.append(2 + ActionDef.MAX_IMPACTS)
	assert_false(bounded.validate().is_valid(), "one impact too many")
	var unsupported := _def(true)
	unsupported.projectile_collision = ActionDef.SWEPT_SELECTED_TARGET
	unsupported.projectile_guidance = ActionDef.TRACK_LOCKED_TARGET
	unsupported.impact_offsets = [12, 14]
	assert_false(unsupported.validate().is_valid(), "Multi-guided rendering/identity is not part of this contract.")
	unsupported.projectile_guidance = &""
	unsupported.stop_on_lost_target = true
	assert_false(unsupported.validate().is_valid(), "Only a melee chain can opt into definitive target-stop.")

	var source := _actor(1, Combatant.Team.PLAYER, Vector2.ZERO)
	var target := _actor(2, Combatant.Team.ENEMY, Vector2(25, 0), 500)
	var actors := {1: source, 2: target}
	var scheduler := ActionScheduler.create(1, 9)
	var delivery := ActionDelivery.create(1, 9)
	var action := _multi_melee_fixture()
	action.category = ActionDef.CLASS_ACTIVE
	action.resource_id = &"fixture_resource"
	action.resource_cost = 4
	action.impact_offsets = [2, 3, 4]
	assert_true(scheduler.register_class_actions(source.actor(), &"rank_1", [action.action_id],
		action.resource_id, 21, 21, 0, 60))
	assert_true(source.state.change_stat_inputs_v101(1, [
		TypedStatContribution.create(&"fixture_fast", StatRegistry.ATTACK_SPEED, StatRegistry.FLAT, 10000)
	]).accepted)
	assert_eq(scheduler.submit(source.actor(), target.actor(), action), &"")
	var diag := ValidationResult.new()
	assert_true(scheduler.advance(100, actors, diag).is_empty())
	assert_true(diag.has_code(IntentRejection.INVALID_PAYLOAD), "200% speed collapses [2,3,4] to [1,2,2].")
	assert_true(scheduler.take_started().is_empty())
	assert_eq(scheduler.resource_amount(source.actor()), 21)
	assert_eq(scheduler.cooldown_ready_tick(source.actor(), action.cooldown_group), 0)
	assert_null(scheduler.active_snapshot(source.actor()))
	assert_true(source.state.change_stat_inputs_v101(1, []).accepted)
	assert_eq(scheduler.submit(source.actor(), target.actor(), action), &"")
	var hits: Array[ActionImpact] = []
	for tick: int in range(101, 107):
		hits.append_array(_step(scheduler, delivery, actors, tick))
	var released: Array[int] = []
	for hit: ActionImpact in hits:
		released.append(hit.tick)
		assert_eq(hit.action.sequence, 1, "Rejected cast consumed no sequence.")
	assert_eq(released, [103, 104, 105])
	assert_eq(scheduler.resource_amount(source.actor()), 17, "One resource debit for the entire accepted cast.")
	assert_eq(scheduler.cooldown_ready_tick(source.actor(), action.cooldown_group), 131)
	assert_eq(target.state.hp(), 200)


func test_multi_ordinals_freeze_the_cast_and_reject_duplicate_forged_or_foreign_children() -> void:
	var source := _actor(1, Combatant.Team.PLAYER, Vector2.ZERO)
	var target := _actor(2, Combatant.Team.ENEMY, Vector2(25, 0), 500)
	var actors := {1: source, 2: target}
	var scheduler := ActionScheduler.create(1, 9)
	var delivery := ActionDelivery.create(1, 9)
	var wide_sequence: int = 4294967297
	scheduler.set("_next_sequence", wide_sequence)
	var action := _multi_melee_fixture()
	assert_eq(scheduler.submit(source.actor(), target.actor(), action), &"")
	# Alter the caller's definition after queueing, not the accepted frozen plan.
	action.impact_offsets[1] = 3
	action.coefficient_bps = 20000
	var seen_ticks: Array[int] = []
	var seen_indices: Array[int] = []
	var first: ActionInstance = null
	for tick: int in range(100, 107):
		if tick == 101:
			assert_true(source.state.change_stat_inputs_v101(1, [
				TypedStatContribution.create(&"fixture_late", StatRegistry.PHYSICAL_ATK, StatRegistry.FLAT, 200)
			]).accepted)
		if tick == 106:
			assert_false(scheduler.can_rebind_weapon(source.actor(), tick), "A child is still owed at end_tick.")
		var diag := ValidationResult.new()
		var batch := scheduler.advance(tick, actors, diag)
		assert_true(diag.is_valid(), diag.summary())
		if not batch.is_empty():
			assert_eq(batch.size(), 1)
			var child := batch[0]
			assert_eq(child.sequence, wide_sequence)
			assert_eq(child.impact_ticks, [102, 104, 106])
			assert_eq(child.release_tick, tick)
			seen_ticks.append(tick)
			seen_indices.append(child.impact_index)
			if first == null:
				first = child.duplicate_instance()
			if tick == 104:
				var forged := first.duplicate_instance()
				forged.release_tick = tick
				var foreign := child.duplicate_instance()
				foreign.attempt_id += 1
				batch.push_front(forged)
				batch.push_front(foreign)
			batch.append(child.duplicate_instance())
		var outcomes := delivery.advance(tick, batch, actors, diag)
		if batch.is_empty():
			assert_true(diag.is_valid(), diag.summary())
		else:
			assert_true(diag.has_code(ActionDelivery.DUPLICATE_RELEASE))
			assert_eq(diag.has_code(ActionDelivery.INVALID_RELEASE), tick == 104)
			assert_eq(outcomes.size(), 1)
			if not outcomes.is_empty():
				assert_eq(outcomes[0].damage.applied, 100, "All children use the frozen cast attack exactly once.")
	assert_eq(seen_ticks, [102, 104, 106])
	assert_eq(seen_indices, [0, 1, 2])
	assert_true(scheduler.can_rebind_weapon(source.actor(), 107))
	assert_eq(scheduler.cooldown_ready_tick(source.actor(), action.cooldown_group), 130)
	assert_eq(target.state.hp(), 200)
	assert_eq(delivery.retained_source_count(), 1)
	var sibling := first.duplicate_instance()
	sibling.impact_index = 1
	assert_eq(first.delivery_key(), wide_sequence)
	assert_eq(sibling.delivery_key(), "4294967297/1")
	var lower := sibling.duplicate_instance()
	lower.sequence = 1
	assert_ne(lower.delivery_key(), sibling.delivery_key(), "No 32-bit sequence truncation.")


func _frozen_heading_fixture() -> ActionDef:
	var def := _def(true)
	def.action_id = &"fixture_frozen_salvo"
	def.origin_family_id = &"fixture_straight_projectile"
	def.category = ActionDef.WEAPON_ACTIVE
	def.cooldown_group = def.action_id
	def.cooldown_ticks = 180
	def.damage_channel = DamageRequest.PHYSICAL
	def.speed_channel = StatRegistry.ATTACK_SPEED
	def.coefficient_bps = 11000
	def.range_units = 280.0
	def.impact_offsets = [12, 20, 28]
	def.recovery_ticks = 28
	def.projectile_collision = ActionDef.FIRST_ELIGIBLE_CONTACT
	def.projectile_speed_units_s = 420.0
	def.projectile_hit_radius = 3.0
	def.projectile_travel_limit_units = 280.0
	def.projectile_expiry_ticks = 81
	def.freeze_projectile_heading = true
	return def


func test_frozen_heading_policy_rejects_single_selected_guided_and_melee_modes() -> void:
	var def := _frozen_heading_fixture()
	assert_true(def.validate().is_valid())
	assert_true(def.duplicate_def().freeze_projectile_heading)
	def.impact_offsets.clear()
	assert_false(def.validate().is_valid(), "Single arrows need no retained heading.")
	def = _frozen_heading_fixture()
	def.projectile_collision = ActionDef.SWEPT_SELECTED_TARGET
	def.projectile_travel_limit_units = 0.0
	assert_false(def.validate().is_valid(), "Selected target must not be bypassed.")
	def.projectile_guidance = ActionDef.TRACK_LOCKED_TARGET
	assert_false(def.validate().is_valid(), "Guided projectiles cannot freeze heading.")
	def = _multi_melee_fixture()
	def.freeze_projectile_heading = true
	assert_false(def.validate().is_valid(), "Locked melee must not ignore target validity.")


func test_frozen_salvo_uses_current_origin_and_first_heading_after_death_range_exit_or_removal() -> void:
	for mode: int in [0, 1, 2]:
		var dir := Vector2.LEFT if mode == 2 else Vector2.RIGHT
		var source := _actor(1, Combatant.Team.PLAYER, Vector2.ZERO)
		var aim := _actor(2, Combatant.Team.ENEMY, Vector2(0, -40), 70)
		var lane_two := _actor(3, Combatant.Team.ENEMY, Vector2(5, 30) + dir * 20.0)
		var lane_three := _actor(4, Combatant.Team.ENEMY, Vector2(8, 60) + dir * 20.0)
		var decoy := _actor(5, Combatant.Team.ENEMY, Vector2(5, 38))
		var actors := {1: source, 2: aim, 3: lane_two, 4: lane_three, 5: decoy}
		var scheduler := ActionScheduler.create(1, 9)
		var delivery := ActionDelivery.create(1, 9)
		var def := _frozen_heading_fixture()
		assert_eq(scheduler.submit(source.actor(), aim.actor(), def), &"")
		def.freeze_projectile_heading = false # The accepted cast owns a detached definition.
		var launches: Array[int] = []
		var victims: Array[int] = []
		var hit_ordinals: Array[int] = []
		for tick: int in range(100, 141):
			var diag := ValidationResult.new()
			assert_true(scheduler.begin_tick(tick, actors, diag))
			var previous := delivery.centers_before_movement(actors)
			if tick == 112:
				aim.position = dir * 18.0 # First release samples after movement, not at cast start.
			if tick == 113 and mode == 1:
				aim.position.y = -400.0
			if tick == 119 and mode == 2:
				assert_eq(aim.state.hp(), 0)
				actors.erase(2)
			if tick == 120:
				source.position = Vector2(5, 30)
			if tick == 128:
				source.position = Vector2(8, 60)
			var releases := scheduler.finish_tick(tick, actors, diag)
			var outcomes := delivery.advance(tick, releases, actors, diag, previous)
			assert_true(diag.is_valid(), diag.summary())
			assert_true(scheduler.take_missed().is_empty())
			for release: ActionInstance in releases:
				launches.append(tick)
				assert_eq(release.sequence, 1)
				assert_eq(release.target.actor_id, 2, "Retain aim identity, not a new target.")
				assert_eq(release.frozen_heading, dir)
				assert_eq(release.release_target, dir * 18.0)
				assert_eq(release.carries_frozen_heading, release.impact_index > 0)
				assert_eq(release.release_origin, source.position)
				var trajectory := delivery.admitted_trajectory(release)
				assert_eq(trajectory.get("endpoint"), source.position + dir * 280.0)
			for hit: ActionImpact in outcomes:
				assert_eq(hit.miss_reason, &"")
				assert_not_null(hit.contact_target)
				if hit.contact_target != null:
					victims.append(hit.contact_target.actor_id)
					hit_ordinals.append(hit.action.impact_index)
		assert_eq(launches, [112, 120, 128])
		assert_eq(victims, [3, 4] if mode == 1 else [2, 3, 4])
		assert_eq(hit_ordinals, [1, 2] if mode == 1 else [0, 1, 2])
		assert_eq(aim.state.hp(), 70 if mode == 1 else 0)
		assert_eq(decoy.state.hp(), 300, "No retarget or piercing.")
		assert_eq(scheduler.cooldown_ready_tick(source.actor(), def.cooldown_group), 280)
		assert_eq(delivery.flight_count(), 1 if mode == 1 else 0)


func test_frozen_salvo_waits_for_first_valid_original_aim_and_never_uses_a_fallback_axis() -> void:
	var source := _actor(1, Combatant.Team.PLAYER, Vector2.ZERO)
	var aim := _actor(2, Combatant.Team.ENEMY, Vector2.ZERO)
	var actors := {1: source, 2: aim}
	var scheduler := ActionScheduler.create(1, 9)
	var delivery := ActionDelivery.create(1, 9)
	var def := _frozen_heading_fixture()
	assert_eq(scheduler.submit(source.actor(), aim.actor(), def), &"")
	var launches: Array[int] = []
	for tick: int in range(100, 129):
		if tick == 120:
			aim.position = Vector2(0, -200)
		if tick == 128:
			actors.erase(2)
		var diag := ValidationResult.new()
		var releases := scheduler.advance(tick, actors, diag)
		var missed := scheduler.take_missed()
		assert_eq(missed.size(), 1 if tick == 112 else 0)
		if not missed.is_empty():
			assert_eq(missed[0].miss_reason, IntentRejection.INVALID_PAYLOAD)
		delivery.advance(tick, releases, actors, diag, delivery.centers_before_movement(actors))
		assert_true(diag.is_valid(), diag.summary())
		for release: ActionInstance in releases:
			launches.append(tick)
			assert_eq(release.frozen_heading, Vector2.UP)
			assert_eq(release.carries_frozen_heading, tick == 128)
			assert_eq(delivery.admitted_trajectory(release).get("endpoint"), Vector2(0, -280))
	assert_eq(launches, [120, 128])


func test_frozen_salvo_cancel_or_caster_retirement_stops_only_unsent_arrows() -> void:
	for retire: bool in [false, true]:
		var source := _actor(1, Combatant.Team.PLAYER, Vector2.ZERO)
		var target := _actor(2, Combatant.Team.ENEMY, Vector2(68, 0))
		var actors := {1: source, 2: target}
		var scheduler := ActionScheduler.create(1, 9)
		var delivery := ActionDelivery.create(1, 9)
		var def := _frozen_heading_fixture()
		assert_eq(scheduler.submit(source.actor(), target.actor(), def), &"")
		var phases: Array[int] = []
		var hits: Array[ActionImpact] = []
		for tick: int in range(100, 170):
			if tick == 115:
				if retire:
					scheduler.forget_actor(source.actor())
					delivery.forget_source(source.actor())
					actors.erase(1)
				else:
					assert_eq(scheduler.cancel(source.actor(), tick), &"")
			var diag := ValidationResult.new()
			var releases := scheduler.advance(tick, actors, diag)
			for _release: ActionInstance in releases:
				phases.append(tick)
			hits.append_array(delivery.advance(tick, releases, actors, diag, delivery.centers_before_movement(actors)))
			assert_true(diag.is_valid(), diag.summary())
		assert_eq(phases, [112])
		assert_eq(hits.size(), 1)
		if not hits.is_empty():
			assert_eq(hits[0].action.impact_index, 0)
			assert_eq(hits[0].damage.applied, 113)
		assert_eq(delivery.flight_count(), 0)
		assert_eq(scheduler.cooldown_ready_tick(source.actor(), def.cooldown_group), 0 if retire else 280)


func test_frozen_heading_rejects_forged_initial_direction_and_zero_heading_followup() -> void:
	var source := _actor(1, Combatant.Team.PLAYER, Vector2.ZERO)
	var target := _actor(2, Combatant.Team.ENEMY, Vector2(260, 0))
	var actors := {1: source, 2: target}
	var scheduler := ActionScheduler.create(1, 9)
	var delivery := ActionDelivery.create(1, 9)
	assert_eq(scheduler.submit(source.actor(), target.actor(), _frozen_heading_fixture()), &"")
	for tick: int in range(100, 121):
		var diag := ValidationResult.new()
		var releases := scheduler.advance(tick, actors, diag)
		if not releases.is_empty():
			var forged := releases[0].duplicate_instance()
			forged.frozen_heading = Vector2.UP if tick == 112 else Vector2.ZERO
			releases.push_front(forged)
		delivery.advance(tick, releases, actors, diag, delivery.centers_before_movement(actors))
		assert_eq(diag.has_code(ActionDelivery.INVALID_RELEASE), tick in [112, 120])
	assert_eq(delivery.flight_count(), 2)


func test_existing_melee_chain_after_original_death_does_not_retarget() -> void:
	var source := _actor(1, Combatant.Team.PLAYER, Vector2.ZERO)
	var target := _actor(2, Combatant.Team.ENEMY, Vector2(25, 0), 60)
	var other := _actor(3, Combatant.Team.ENEMY, Vector2(10, 0))
	var actors := {1: source, 2: target, 3: other}
	var scheduler := ActionScheduler.create(1, 9)
	var delivery := ActionDelivery.create(1, 9)
	var def := _multi_melee_fixture()
	def.stop_on_lost_target = true
	assert_eq(scheduler.submit(source.actor(), target.actor(), def), &"")
	var hits: Array[ActionImpact] = []
	var misses: Array[ActionImpact] = []
	for tick: int in range(100, 107):
		hits.append_array(_step(scheduler, delivery, actors, tick))
		misses.append_array(scheduler.take_missed())
	assert_eq(hits.size(), 1)
	assert_eq(misses.size(), 1)
	if not misses.is_empty():
		assert_eq(misses[0].action.impact_index, 1)
		assert_eq(misses[0].miss_reason, IntentRejection.TARGET_DEAD)
	assert_eq(target.state.hp(), 0)
	assert_eq(other.state.hp(), 300)
