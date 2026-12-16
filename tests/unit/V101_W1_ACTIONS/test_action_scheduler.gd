extends GutTest
## W1.04b timeline tests; no delivery, HP or normal-launch claim.

func _actor(id: int, team: Combatant.Team, pos: Vector2, generation: int = 1) -> Combatant:
	var base := StatBlock.create(300, 132, 32)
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


func _actors() -> Dictionary:
	return {1: _actor(1, Combatant.Team.PLAYER, Vector2.ZERO), 2: _actor(2, Combatant.Team.ENEMY, Vector2(30, 0))}


func _sword() -> ActionDef:
	var def := ActionDef.new()
	def.action_id = &"fixture_sword_normal"
	def.origin_family_id = &"sword"
	def.cooldown_group = &"sword_normal"
	def.range_units = 30.0
	def.windup_ticks = 12
	def.recovery_ticks = 18
	def.cooldown_ticks = 30
	def.cancel_windows = [Vector2i(5, 6), Vector2i(15, 16)]
	def.cancel_successors = [ActionDef.NO_SUCCESSOR, ActionDef.WEAPON_ACTIVE]
	return def


func _wand() -> ActionDef:
	var def := _sword()
	def.action_id = &"fixture_wand_normal"
	def.origin_family_id = &"wand"
	def.cooldown_group = &"wand_normal"
	def.delivery_kind = ActionDef.PROJECTILE
	def.damage_channel = DamageRequest.MAGIC
	def.speed_channel = StatRegistry.CAST_SPEED
	def.range_units = 90.0
	def.projectile_speed_units_s = 300.0
	def.projectile_collision = ActionDef.FIXED_ENDPOINT
	def.projectile_hit_radius = 8.0
	def.projectile_expiry_ticks = 60
	return def


func _advance(scheduler: ActionScheduler, actors: Dictionary, first: int, last: int) -> Array[ActionInstance]:
	var out: Array[ActionInstance] = []
	for tick: int in range(first, last + 1):
		var diag := ValidationResult.new()
		out.append_array(scheduler.advance(tick, actors, diag))
		assert_true(diag.is_valid(), diag.summary())
	return out


func test_sword_timeline_snapshot_and_single_release() -> void:
	var actors := _actors()
	var scheduler := ActionScheduler.create(1, 9)
	var source: Combatant = actors[1]
	var target: Combatant = actors[2]
	var def := _sword()
	assert_eq(scheduler.submit(source.actor(), target.actor(), def), &"")
	assert_eq(scheduler.cooldown_ready_tick(source.actor(), def.cooldown_group), 0)
	def.coefficient_bps = 99999
	assert_eq(_advance(scheduler, actors, 100, 111).size(), 0)
	assert_eq(scheduler.cooldown_ready_tick(source.actor(), def.cooldown_group), 130)
	var rows: Array[TypedStatContribution] = [TypedStatContribution.create(&"buff", &"physical_atk", &"flat", 50)]
	assert_true(source.state.change_stat_inputs_v101(1, rows).accepted)
	var releases := _advance(scheduler, actors, 112, 112)
	assert_eq(releases.size(), 1)
	assert_eq(releases[0].source_stats.physical_atk, 132)
	assert_eq(releases[0].definition.coefficient_bps, 10000)
	assert_eq(releases[0].release_tick, 112)
	assert_eq(releases[0].end_tick, 130)
	assert_eq(releases[0].impact_key(), "1/9/1/0/1/2")
	releases[0].source_stats.physical_atk = 0
	assert_eq(scheduler.active_snapshot(source.actor()).source_stats.physical_atk, 132)
	assert_eq(_advance(scheduler, actors, 113, 130).size(), 0)
	assert_null(scheduler.active_snapshot(source.actor()))
	assert_eq(target.state.hp(), 300, "Release does not mutate HP.")


func test_queue_capacity_and_next_action_start_at_recovery_end() -> void:
	var actors := _actors()
	var scheduler := ActionScheduler.create(1, 1)
	var a: Combatant = actors[1]
	var b: Combatant = actors[2]
	assert_eq(scheduler.submit(a.actor(), b.actor(), _sword()), &"")
	assert_eq(scheduler.submit(a.actor(), b.actor(), _sword()), ActionScheduler.QUEUE_FULL)
	_advance(scheduler, actors, 100, 100)
	assert_eq(scheduler.submit(a.actor(), b.actor(), _sword()), &"")
	assert_eq(scheduler.submit(a.actor(), b.actor(), _sword()), ActionScheduler.QUEUE_FULL)
	assert_eq(_advance(scheduler, actors, 101, 129).size(), 1)
	assert_eq(scheduler.active_snapshot(a.actor()).sequence, 1)
	assert_eq(_advance(scheduler, actors, 130, 130).size(), 0)
	assert_eq(scheduler.active_snapshot(a.actor()).start_tick, 130)
	assert_eq(scheduler.active_snapshot(a.actor()).sequence, 2)


func test_cancel_before_and_after_release_does_not_refund_cooldown() -> void:
	var actors := _actors()
	var a: Combatant = actors[1]
	var b: Combatant = actors[2]
	for cancel_tick: int in [105, 115]:
		var scheduler := ActionScheduler.create(1, 1)
		assert_eq(scheduler.submit(a.actor(), b.actor(), _sword()), &"")
		var prior := _advance(scheduler, actors, 100, cancel_tick - 1)
		assert_eq(prior.size(), 0 if cancel_tick == 105 else 1)
		assert_eq(scheduler.cancel(a.actor(), cancel_tick), &"")
		assert_eq(scheduler.cooldown_ready_tick(a.actor(), &"sword_normal"), 130)
		assert_eq(_advance(scheduler, actors, cancel_tick, 129).size(), 0)


func test_cancel_window_and_actual_successor_category() -> void:
	var actors := _actors()
	var scheduler := ActionScheduler.create(1, 1)
	var a: Combatant = actors[1]
	var b: Combatant = actors[2]
	scheduler.submit(a.actor(), b.actor(), _sword())
	_advance(scheduler, actors, 100, 103)
	assert_eq(scheduler.cancel(a.actor(), 104), ActionScheduler.CANCEL_DENIED)
	_advance(scheduler, actors, 104, 104)
	scheduler.submit(a.actor(), b.actor(), _sword())
	assert_eq(scheduler.cancel(a.actor(), 105), ActionScheduler.CANCEL_DENIED)
	assert_eq(_advance(scheduler, actors, 105, 112).size(), 1)


func test_queued_target_revalidation_and_contact_miss() -> void:
	var actors := _actors()
	var scheduler := ActionScheduler.create(1, 1)
	var a: Combatant = actors[1]
	var b: Combatant = actors[2]
	scheduler.submit(a.actor(), b.actor(), _sword())
	_advance(scheduler, actors, 100, 110)
	scheduler.submit(a.actor(), b.actor(), _sword())
	b.position = Vector2(31, 0)
	assert_eq(_advance(scheduler, actors, 111, 129).size(), 0)
	var diag := ValidationResult.new()
	assert_eq(scheduler.advance(130, actors, diag).size(), 0)
	assert_true(diag.has_code(IntentRejection.OUT_OF_REACH))
	assert_null(scheduler.active_snapshot(a.actor()))
	assert_eq(scheduler.cooldown_ready_tick(a.actor(), &"sword_normal"), 0)


func test_wand_release_and_data_only_variant_use_same_scheduler() -> void:
	var actors := _actors()
	var scheduler := ActionScheduler.create(1, 7)
	var a: Combatant = actors[1]
	var b: Combatant = actors[2]
	b.position = Vector2(90, 0)
	var def := _wand()
	scheduler.submit(a.actor(), b.actor(), def)
	var first := _advance(scheduler, actors, 100, 112)
	assert_eq(first.size(), 1)
	assert_eq(first[0].definition.damage_channel, DamageRequest.MAGIC)
	assert_eq(first[0].release_target, Vector2(90, 0))
	assert_eq(first[0].definition.projectile_speed_units_s, 300.0)
	def.action_id = &"fixture_third_variant"
	def.coefficient_bps = 15000
	def.windup_ticks = 3
	scheduler.submit(a.actor(), b.actor(), def)
	var second := _advance(scheduler, actors, 113, 133)
	assert_eq(second.size(), 1)
	assert_eq(second[0].definition.action_id, &"fixture_third_variant")
	assert_eq(second[0].definition.coefficient_bps, 15000)
	assert_eq(second[0].release_tick, 133)


func test_same_tick_releases_are_sorted_and_stale_scope_rejected() -> void:
	var actors := _actors()
	var scheduler := ActionScheduler.create(1, 2)
	var a: Combatant = actors[1]
	var b: Combatant = actors[2]
	assert_eq(scheduler.submit(ActorRef.create(2, 1), b.actor(), _sword()), IntentRejection.GENERATION_MISMATCH)
	scheduler.submit(b.actor(), a.actor(), _sword())
	scheduler.submit(a.actor(), b.actor(), _sword())
	var releases := _advance(scheduler, actors, 100, 112)
	assert_eq(releases.size(), 2)
	assert_eq(releases[0].source.actor_id, 1)
	assert_eq(releases[1].source.actor_id, 2)
	assert_ne(releases[0].impact_key(), releases[1].impact_key())
	var diag := ValidationResult.new()
	assert_eq(scheduler.advance(112, actors, diag).size(), 0)
	assert_true(diag.has_code(ActionScheduler.INVALID_TICK))
	assert_eq(_advance(scheduler, actors, 113, 113).size(), 0)


func test_invalid_def_and_resource_pending_do_not_consume_cooldown() -> void:
	var actors := _actors()
	var scheduler := ActionScheduler.create(1, 1)
	var a: Combatant = actors[1]
	var b: Combatant = actors[2]
	var bad := _sword()
	bad.damage_channel = &"unknown"
	assert_eq(scheduler.submit(a.actor(), b.actor(), bad), IntentRejection.INVALID_PAYLOAD)
	bad = _sword()
	bad.cancel_windows = [Vector2i(6, 5)]
	assert_eq(scheduler.submit(a.actor(), b.actor(), bad), IntentRejection.INVALID_PAYLOAD)
	var class_def := _sword()
	class_def.category = ActionDef.CLASS_ACTIVE
	class_def.resource_id = &"fixture_resource"
	class_def.resource_cost = 20
	assert_eq(scheduler.submit(a.actor(), b.actor(), class_def), &"")
	var diag := ValidationResult.new()
	assert_eq(scheduler.advance(100, actors, diag).size(), 0)
	assert_true(diag.has_code(ActionScheduler.RESOURCE_PENDING))
	assert_eq(scheduler.cooldown_ready_tick(a.actor(), class_def.cooldown_group), 0)


func test_attempt_actor_removal_drops_unreleased_action() -> void:
	var actors := _actors()
	var scheduler := ActionScheduler.create(1, 1)
	var a: Combatant = actors[1]
	var b: Combatant = actors[2]
	scheduler.submit(a.actor(), b.actor(), _sword())
	_advance(scheduler, actors, 100, 104)
	scheduler.forget_actor(a.actor())
	assert_eq(_advance(scheduler, actors, 105, 130).size(), 0)
	assert_null(scheduler.active_snapshot(a.actor()))

func _successor() -> ActionDef:
	var def := _sword()
	def.action_id = &"fixture_successor"
	def.cooldown_group = &"successor"
	def.category = ActionDef.WEAPON_ACTIVE
	return def


func test_cancel_successor_allowed_in_both_command_orders() -> void:
	for cancel_first: bool in [true, false]:
		var actors := _actors()
		var scheduler := ActionScheduler.create(1, 1)
		var a: Combatant = actors[1]
		var b: Combatant = actors[2]
		assert_eq(scheduler.submit(a.actor(), b.actor(), _sword()), &"")
		_advance(scheduler, actors, 100, 104)
		if cancel_first:
			assert_eq(scheduler.cancel(a.actor(), 105), &"")
			assert_eq(scheduler.submit(a.actor(), b.actor(), _successor()), &"")
		else:
			assert_eq(scheduler.submit(a.actor(), b.actor(), _successor()), &"")
			assert_eq(scheduler.cancel(a.actor(), 105), &"")
		assert_eq(_advance(scheduler, actors, 105, 105).size(), 0)
		assert_eq(scheduler.active_snapshot(a.actor()).start_tick, 105)
		assert_eq(scheduler.active_snapshot(a.actor()).definition.category, ActionDef.WEAPON_ACTIVE)
		assert_eq(scheduler.cooldown_ready_tick(a.actor(), &"sword_normal"), 130)


func test_cancel_cannot_transition_to_forbidden_successor_in_either_order() -> void:
	for cancel_first: bool in [true, false]:
		var actors := _actors()
		var scheduler := ActionScheduler.create(1, 1)
		var a: Combatant = actors[1]
		var b: Combatant = actors[2]
		var def := _sword()
		def.cancel_successors = [ActionDef.NO_SUCCESSOR]
		assert_eq(scheduler.submit(a.actor(), b.actor(), def), &"")
		_advance(scheduler, actors, 100, 104)
		if cancel_first:
			assert_eq(scheduler.cancel(a.actor(), 105), &"")
			assert_eq(scheduler.submit(a.actor(), b.actor(), _successor()), ActionScheduler.CANCEL_DENIED)
			assert_eq(_advance(scheduler, actors, 105, 105).size(), 0)
			assert_null(scheduler.active_snapshot(a.actor()))
			# Restriction is consumed at tick 105, not a permanent category ban.
			assert_eq(scheduler.submit(a.actor(), b.actor(), _successor()), &"")
			_advance(scheduler, actors, 106, 106)
			assert_eq(scheduler.active_snapshot(a.actor()).start_tick, 106)
		else:
			assert_eq(scheduler.submit(a.actor(), b.actor(), _successor()), &"")
			assert_eq(scheduler.cancel(a.actor(), 105), ActionScheduler.CANCEL_DENIED)
			_advance(scheduler, actors, 105, 105)
			assert_eq(scheduler.active_snapshot(a.actor()).start_tick, 100)


func test_cancel_remains_accepted_when_allowed_successor_fails_start() -> void:
	for cancel_first: bool in [true, false]:
		var actors := _actors()
		var scheduler := ActionScheduler.create(1, 1)
		var a: Combatant = actors[1]
		var b: Combatant = actors[2]
		assert_eq(scheduler.submit(a.actor(), b.actor(), _sword()), &"")
		_advance(scheduler, actors, 100, 104)
		if cancel_first:
			assert_eq(scheduler.cancel(a.actor(), 105), &"")
			assert_eq(scheduler.submit(a.actor(), b.actor(), _successor()), &"")
		else:
			assert_eq(scheduler.submit(a.actor(), b.actor(), _successor()), &"")
			assert_eq(scheduler.cancel(a.actor(), 105), &"")
		b.position = Vector2(31, 0)
		var diag := ValidationResult.new()
		assert_eq(scheduler.advance(105, actors, diag).size(), 0)
		assert_true(diag.has_code(IntentRejection.OUT_OF_REACH))
		assert_null(scheduler.active_snapshot(a.actor()))
		assert_eq(scheduler.cooldown_ready_tick(a.actor(), &"successor"), 0)
		assert_eq(scheduler.cooldown_ready_tick(a.actor(), &"sword_normal"), 130)
		assert_eq(_advance(scheduler, actors, 106, 112).size(), 0)


func test_weapon_rebind_waits_for_unspent_zero_recovery_release_and_drops_only_unstarted_weapon() -> void:
	var scheduler := ActionScheduler.create(1, 9)
	assert_true(scheduler.has_method(&"can_rebind_weapon"), "The scheduler exposes its actual safe weapon boundary.")
	assert_true(scheduler.has_method(&"discard_unstarted_weapon_for_rebind"))
	if not scheduler.has_method(&"can_rebind_weapon"):
		return
	var actors := _actors()
	var a: Combatant = actors[1]
	var b: Combatant = actors[2]
	var old := _sword()
	old.recovery_ticks = 0
	old.cancel_windows.clear()
	old.cancel_successors.clear()
	assert_eq(scheduler.submit(a.actor(), b.actor(), old), &"")
	assert_eq(_advance(scheduler, actors, 0, 11).size(), 0)
	var next := _wand()
	assert_eq(scheduler.submit(a.actor(), b.actor(), next), &"")
	assert_false(bool(scheduler.call(&"can_rebind_weapon", a.actor(), 12)), "End tick still owes its release.")
	assert_false(bool(scheduler.call(&"discard_unstarted_weapon_for_rebind", a.actor(), 12)))
	assert_eq(scheduler.submit(a.actor(), b.actor(), next), ActionScheduler.QUEUE_FULL)
	var diag := ValidationResult.new()
	assert_true(scheduler.begin_tick(12, actors, diag), diag.summary())
	assert_false(bool(scheduler.call(&"can_rebind_weapon", a.actor(), 13)), "An open tick is not a boundary.")
	assert_eq(scheduler.finish_tick(12, actors, diag).size(), 1)
	# At begin_tick(12) the already queued action can start. A committed successor,
	# unlike an unstarted weapon request, must not be cut off or discarded.
	assert_false(bool(scheduler.call(&"can_rebind_weapon", a.actor(), 13)))
	assert_false(bool(scheduler.call(&"can_rebind_weapon", ActorRef.create(2, 1), 13)))
	assert_eq(_advance(scheduler, actors, 13, 41).size(), 1)
	assert_true(bool(scheduler.call(&"can_rebind_weapon", a.actor(), 42)))
	assert_false(bool(scheduler.call(&"can_rebind_weapon", a.actor(), 43)))
	var queued := _sword()
	assert_eq(scheduler.submit(a.actor(), b.actor(), queued), &"")
	assert_true(bool(scheduler.call(&"discard_unstarted_weapon_for_rebind", a.actor(), 42)))
	assert_eq(scheduler.cooldown_ready_tick(a.actor(), queued.cooldown_group), 0)
	assert_eq(scheduler.take_cancelled().size(), 0)
	assert_eq(scheduler.submit(a.actor(), b.actor(), queued), &"", "The same queue is free after a committed rebind.")
	assert_eq(_advance(scheduler, actors, 42, 42).size(), 0)
	assert_eq(scheduler.cooldown_ready_tick(a.actor(), queued.cooldown_group), 72)


func test_weapon_rebind_leaves_an_unrelated_queued_class_action_and_its_resource_authority() -> void:
	var scheduler := ActionScheduler.create(1, 9)
	assert_true(scheduler.has_method(&"discard_unstarted_weapon_for_rebind"))
	if not scheduler.has_method(&"discard_unstarted_weapon_for_rebind"):
		return
	var actors := _actors()
	var a: Combatant = actors[1]
	var b: Combatant = actors[2]
	var class_skill := _sword()
	class_skill.category = ActionDef.CLASS_ACTIVE
	class_skill.action_id = &"fixture_class_skill"
	class_skill.cooldown_group = &"fixture_class"
	class_skill.resource_id = &"fixture_mana"
	class_skill.resource_cost = 3
	var ids: Array[StringName] = [class_skill.action_id]
	assert_true(scheduler.register_class_actions(a.actor(), &"rank_1", ids, &"fixture_mana", 10, 10, 0, 1))
	assert_eq(scheduler.submit(a.actor(), b.actor(), class_skill), &"")
	assert_true(bool(scheduler.call(&"discard_unstarted_weapon_for_rebind", a.actor(), 0)))
	assert_eq(scheduler.resource_amount(a.actor()), 10)
	assert_eq(scheduler.submit(a.actor(), b.actor(), _sword()), ActionScheduler.QUEUE_FULL)
	assert_eq(_advance(scheduler, actors, 0, 12).size(), 1)
	assert_eq(scheduler.resource_amount(a.actor()), 7)
	assert_eq(scheduler.cooldown_ready_tick(a.actor(), class_skill.cooldown_group), 30)
