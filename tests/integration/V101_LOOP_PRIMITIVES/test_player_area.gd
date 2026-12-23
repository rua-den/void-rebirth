extends "res://tests/unit/V101_LOOP_RESOURCE/resource_case.gd"
## V101-D52: player area actions through the shared telegraph, scheduler and delivery. Every
## action is synthetic; the typed host and fixtures come from the shared resource case.

const BURST: StringName = &"burst"
const PLAYER_CATEGORIES: Array[StringName] = [ActionDef.NORMAL, ActionDef.WEAPON_ACTIVE, ActionDef.CLASS_ACTIVE]


func _burst(windup: int, offsets: Array = [], category: StringName = ActionDef.WEAPON_ACTIVE,
		radius: float = 50.0, cap: int = 8) -> ActionDef:
	var def := _action(BURST, category, ActionDef.INSTANT)
	def.windup_ticks = windup
	def.impact_offsets.assign(offsets)
	def.recovery_ticks = 1 if offsets.is_empty() else int(offsets.back()) - windup + 1
	def.cooldown_ticks = 60
	def.area_shape = ImpactShape.circle(Vector2.ZERO, radius)
	def.area_center_source = true
	def.area_max_targets = cap
	if category == ActionDef.CLASS_ACTIVE:
		def.resource_id = &"rage"
		def.resource_cost = 3000
	return def


## A hero holding `def` (plus a plain normal when it is not one) and one foe per position.
func _arm(def: ActionDef, positions: Array = [Vector2(30, 0)],
		team: Combatant.Team = Combatant.Team.PLAYER) -> Array[ActorRef]:
	_start_host()
	var actions: Array[ActionDef] = [def]
	if def.category != ActionDef.NORMAL:
		actions.push_front(_action(&"strike"))
	hero = _spawn(team, Vector2.ZERO, 1000, actions)
	var foes: Array[ActorRef] = []
	var other := Combatant.Team.ENEMY if team == Combatant.Team.PLAYER else Combatant.Team.PLAYER
	for position: Vector2 in positions:
		var claw := _action(&"claw")
		claw.origin_family_id = &"claw"
		foes.append(_spawn(other, position, 10000, [claw]))
	if def.category == ActionDef.CLASS_ACTIVE:
		var ids: Array[StringName] = [def.action_id]
		assert_true(host.register_class_actions(hero, &"rank_1", ids, &"rage", 10000, 10000, 0, 30))
	return foes


func _place(actor: ActorRef, position: Vector2) -> void:
	host._combatants[actor.actor_id].position = position


## Every event of the next `ticks` steps.
func _run(ticks: int) -> Array[SimEvent]:
	var events: Array[SimEvent] = []
	for i: int in ticks:
		events.append_array(host.step().events)
	return events


func _of(events: Array[SimEvent], type: StringName) -> Array:
	return events.filter(func(event: SimEvent) -> bool: return event.type == type)


## [tick, victim actor id] per landed hit, in committed order.
func _landed(events: Array[SimEvent]) -> Array:
	return _of(events, SimEvent.ATTACK_HIT).map(func(event: SimEvent) -> Array:
		return [event.tick, event.other_actor.actor_id])


func test_warning_minimum_is_chosen_by_source_team() -> void:
	var shape := ImpactShape.circle(Vector2.ZERO, 10.0)
	var source := ActorRef.create(1, 1)
	var cases := [
		[Combatant.Team.PLAYER, false, 0, false], [Combatant.Team.PLAYER, false, 1, true],
		[Combatant.Team.PLAYER, true, 1, true],
		[Combatant.Team.ENEMY, false, 29, false], [Combatant.Team.ENEMY, false, 30, true],
		[Combatant.Team.ENEMY, true, 44, false], [Combatant.Team.ENEMY, true, 45, true],
	]
	for row: Array in cases:
		var made := TelegraphedImpact.create(&"area", shape, source, 1, 10, 10 + row[2], row[1], row[0])
		assert_eq(made != null, row[3], str(row))
	assert_null(TelegraphedImpact.create(&"area", shape, source, 1, 0, 29), "enemy is the default")
	var player := TelegraphedImpact.create(&"area", shape, source, 1, 0, 1, false, Combatant.Team.PLAYER)
	assert_true(player.duplicate_impact().is_valid(), "the copy keeps the source team")
	assert_true(player.impact_is_due_once(1))
	assert_null(player.repeat_at(1), "a later impact needs a later tick")
	var later := player.repeat_at(4)
	assert_eq([later.get_warning_tick(), later.get_impact_tick(), later.get_identity()], [0, 4, &"area"])
	assert_true(later.impact_is_due_once(4))
	assert_false(later.impact_is_due_once(4))
	later.cancel()
	assert_null(later.repeat_at(9))


func test_each_player_category_lands_an_instant_area_after_one_tick() -> void:
	for category: StringName in PLAYER_CATEGORIES:
		var foes := _arm(_burst(1, [], category), [Vector2(30, 0), Vector2(-40, 0)])
		var started := _use(BURST, foes[0])
		assert_eq(_of(started.events, SimEvent.ACTION_STARTED).size(), 1, String(category))
		assert_eq(_landed(started.events).size(), 0, "one tick of warning")
		assert_eq(_landed(_run(1)), [[1, foes[0].actor_id], [1, foes[1].actor_id]], String(category))


func test_player_area_without_one_tick_is_rejected_without_any_spend() -> void:
	for category: StringName in PLAYER_CATEGORIES:
		var def := _burst(0, [], category)
		def.area_boss = true
		var foes := _arm(def)
		var result := _use(BURST, foes[0])
		assert_true(_rejected(result, IntentRejection.INVALID_PAYLOAD), String(category))
		assert_eq(result.events.size(), 0)
		assert_eq(host._scheduler.cooldown_ready_tick(hero, BURST), 0)
		if category == ActionDef.CLASS_ACTIVE:
			assert_eq(_amount(), 10000, "no debit")


func test_enemy_minimum_still_binds_the_same_area_data() -> void:
	for row: Array in [[29, false, 0], [30, false, 1], [44, true, 0], [45, true, 1]]:
		var def := _burst(row[0])
		def.area_boss = row[1]
		var foes := _arm(def, [Vector2(30, 0)], Combatant.Team.ENEMY)
		assert_eq(_of(_use(BURST, foes[0]).events, SimEvent.ACTION_STARTED).size(), row[2], str(row))
	var foes := _arm(_burst(29, [29, 35]), [Vector2(30, 0)], Combatant.Team.ENEMY)
	assert_true(_rejected(_use(BURST, foes[0]), IntentRejection.INVALID_PAYLOAD), "several impacts change nothing")


func test_reach_units_per_shape_and_repeats() -> void:
	var def := _burst(1)
	assert_eq(def.area_reach_units(), 50.0)
	def.area_shape = ImpactShape.ring(Vector2.ZERO, 20.0, 70.0)
	assert_eq(def.area_reach_units(), 70.0)
	def.area_shape = ImpactShape.cone(Vector2.ZERO, Vector2.RIGHT, 80.0, 90.0)
	assert_eq(def.area_reach_units(), 80.0)
	def.area_shape = ImpactShape.line(Vector2.ZERO, Vector2.RIGHT, 120.0, 30.0)
	assert_eq(def.area_reach_units(), 120.0)
	def.area_shape = ImpactShape.circle(Vector2.ZERO, 10.0).repeated(PackedVector2Array([Vector2(30, 0), Vector2(0, -60)]))
	assert_eq(def.area_reach_units(), 70.0)
	def.area_shape = null
	assert_eq(def.area_reach_units(), 0.0)


func test_player_caster_centred_shape_uses_its_reach_as_range() -> void:
	for category: StringName in PLAYER_CATEGORIES:
		var def := _burst(1, [], category)
		def.range_units = 0.0
		var foes := _arm(def, [Vector2(50, 0)])
		assert_eq(_of(_use(BURST, foes[0]).events, SimEvent.ACTION_STARTED).size(), 1, "at the edge")
		assert_eq(_landed(_run(1)).size(), 1)
		def.range_units = 500.0
		foes = _arm(def, [Vector2(51, 0)])
		assert_true(_rejected(_use(BURST, foes[0]), IntentRejection.OUT_OF_REACH), "authored range is not used")


func test_weapon_rebind_takes_the_new_shape_reach_as_range() -> void:
	var foes := _arm(_burst(1, [], ActionDef.WEAPON_ACTIVE, 20.0), [Vector2(50, 0)])
	assert_true(_rejected(_use(BURST, foes[0]), IntentRejection.OUT_OF_REACH), "old reach")
	var wide := _burst(1)
	wide.range_units = 0.0
	var actions: Array[ActionDef] = [_action(&"strike"), wide]
	var committed: Array = []
	assert_eq(host.queue_boundary_action(hero, 1, func() -> bool:
		var token := host.prepare_weapon_rebind(hero, actions, &"strike")
		committed.append(host.commit_weapon_rebind(hero, token))
		return true), &"")
	host.step()
	assert_eq(committed, [true])
	assert_eq(wide.range_units, 0.0, "the authored definition is not written")
	assert_eq(_of(_use(BURST, foes[0]).events, SimEvent.ACTION_STARTED).size(), 1)
	assert_eq(_landed(_run(1)).size(), 1)


func test_enemy_and_target_centred_areas_keep_the_authored_range() -> void:
	var def := _burst(30, [], ActionDef.WEAPON_ACTIVE, 20.0)
	def.range_units = 200.0
	var foes := _arm(def, [Vector2(60, 0)], Combatant.Team.ENEMY)
	assert_eq(_of(_use(BURST, foes[0]).events, SimEvent.ACTION_STARTED).size(), 1)
	def.area_center_source = false
	foes = _arm(def, [Vector2(60, 0)])
	assert_eq(_of(_use(BURST, foes[0]).events, SimEvent.ACTION_STARTED).size(), 1)


func test_one_and_eighteen_impacts_land_on_their_ticks() -> void:
	var foes := _arm(_burst(1))
	var events := _use(BURST, foes[0]).events
	events.append_array(_run(30))
	assert_eq(_landed(events), [[1, foes[0].actor_id]])
	var offsets := range(1, 19)
	for category: StringName in PLAYER_CATEGORIES:
		foes = _arm(_burst(1, offsets, category))
		events = _use(BURST, foes[0]).events
		events.append_array(_run(40))
		assert_eq(_of(events, SimEvent.ACTION_STARTED).size(), 1, "one cast, one warning")
		var hits := _of(events, SimEvent.ATTACK_HIT)
		assert_eq(hits.map(func(event: SimEvent) -> int: return event.tick), offsets, String(category))
		assert_eq(hits.map(func(event: SimEvent) -> int: return event.impact_index), range(18))
		assert_true(hits.all(func(event: SimEvent) -> bool: return event.applied_damage == 100))
		assert_eq(host.actor_state(foes[0]).hp(), 10000 - 1800)


func test_impact_plan_bounds_and_rejections() -> void:
	assert_eq(ActionDef.MAX_IMPACTS, 18)
	assert_true(_burst(1, range(1, 19)).validate().is_valid())
	assert_false(_burst(1, range(1, 20)).validate().is_valid(), "19 impacts")
	assert_false(_burst(1, [1]).validate().is_valid(), "one impact has no plan")
	assert_false(_burst(1, [1, 1]).validate().is_valid(), "offsets must increase")
	assert_false(_burst(1, [2, 3]).validate().is_valid(), "plan starts at windup")
	var bare := _burst(1, [1, 5])
	bare.area_shape = null
	bare.area_center_source = false
	bare.area_max_targets = 0
	assert_false(bare.validate().is_valid(), "INSTANT without a shape has no plan")
	var zoned := _burst(1, [1, 5])
	zoned.area_zone_duration_ticks = 60
	zoned.area_zone_pulse_interval_ticks = 30
	assert_false(zoned.validate().is_valid(), "several impacts with a ground zone")
	zoned.impact_offsets.clear()
	assert_true(zoned.validate().is_valid(), "one impact with a zone stays legal")


func test_death_impact_with_a_plan_is_refused_at_spawn() -> void:
	_start_host()
	var spawn := ActorSpawn.new()
	var base := StatBlock.create(100, 10, 0)
	spawn.profile = ClassStatProfile.create(&"fixture", &"w3", base, StatBlock.new())
	spawn.definition_id = &"fixture"
	spawn.team = Combatant.Team.ENEMY
	var claw := _action(&"claw")
	spawn.action_definitions = [claw]
	spawn.normal_action_id = claw.action_id
	spawn.death_action = _burst(45, [45, 50])
	var diag := ValidationResult.new()
	assert_null(host.register_actor(spawn, diag))
	assert_false(diag.is_valid())


func test_targets_are_chosen_again_at_each_impact_up_to_the_cap() -> void:
	var foes := _arm(_burst(1, [1, 3, 5], ActionDef.WEAPON_ACTIVE, 50.0, 2),
		[Vector2(10, 0), Vector2(20, 0), Vector2(30, 0)])
	var events := _use(BURST, foes[0]).events
	events.append_array(_run(1))
	_place(foes[0], Vector2(200, 0))
	events.append_array(_run(2))
	_place(foes[2], Vector2(5, 0))
	events.append_array(_run(2))
	var a := foes[0].actor_id
	var b := foes[1].actor_id
	var c := foes[2].actor_id
	assert_eq(_landed(events), [[1, a], [1, b], [3, b], [3, c], [5, c], [5, b]])


func test_center_and_aim_are_frozen_at_the_accepted_start() -> void:
	for centred: bool in [true, false]:
		var def := _burst(1, [1, 4])
		def.area_shape = ImpactShape.cone(Vector2.ZERO, Vector2.RIGHT, 60.0, 60.0) if centred \
			else ImpactShape.circle(Vector2.ZERO, 15.0)
		def.area_center_source = centred
		var foes := _arm(def, [Vector2(0, 40), Vector2(0, -40)])
		var started := _use(BURST, foes[0])
		var shape: ImpactShape = _of(started.events, SimEvent.ACTION_STARTED)[0].area_shape
		assert_eq(shape.center, Vector2.ZERO if centred else Vector2(0, 40))
		_run(1)
		# The aimed foe leaves, the other one walks into the frozen area.
		_place(foes[0], Vector2(0, -40))
		_place(foes[1], Vector2(0, 40))
		assert_eq(_landed(_run(3)), [[4, foes[1].actor_id]], "centred %s" % centred)


func test_a_moving_caster_leaves_the_area_where_the_cast_started() -> void:
	var def := _burst(1, [1, 4, 8])
	def.area_shape = ImpactShape.cone(Vector2.ZERO, Vector2.RIGHT, 60.0, 60.0)
	var foes := _arm(def, [Vector2(40, 0), Vector2(-40, 0)])
	_use(BURST, foes[0])
	_run(1)
	# The caster walks behind the second foe; neither origin nor heading follows.
	_place(hero, Vector2(-100, 0))
	host._combatants[hero.actor_id].facing = Vector2.LEFT
	var events := _run(8)
	assert_eq(_landed(events), [[4, foes[0].actor_id], [8, foes[0].actor_id]])


func test_impacts_that_collide_after_speed_scaling_reject_the_cast() -> void:
	for row: Array in [[[10, 11], 11000, false], [[1, 2], 20000, false], [[3, 4], 20000, false], [[10, 11], 10000, true],
			[[1, 3, 5], 20000, true], [[2, 4, 6], 20000, true]]:
		var def := _burst(row[0][0], row[0])
		var foes := _arm(def)
		var rows: Array[TypedStatContribution] = [TypedStatContribution.create(
			&"gear", StatRegistry.ATTACK_SPEED, StatRegistry.FLAT, row[1] - 10000)]
		assert_eq(host.queue_stat_change_v101(hero, 1, rows), &"")
		var result := _use(BURST, foes[0])
		assert_eq(_rejected(result, IntentRejection.INVALID_PAYLOAD), not row[2], str(row))
		assert_eq(_of(result.events, SimEvent.ACTION_STARTED).size(), 1 if row[2] else 0, str(row))
		assert_eq(host._scheduler.cooldown_ready_tick(hero, BURST) == 0, not row[2], str(row))


func test_later_impacts_outlive_the_aimed_target_but_not_the_caster() -> void:
	var foes := _arm(_burst(1, [1, 3, 5]), [Vector2(10, 0), Vector2(20, 0)])
	_use(BURST, foes[0])
	_run(1)
	assert_true(host.remove_actor(foes[0]))
	assert_eq(_landed(_run(4)), [[3, foes[1].actor_id], [5, foes[1].actor_id]])
	foes = _arm(_burst(1, [1, 3, 5]))
	_use(BURST, foes[0])
	_run(1)
	assert_true(host.remove_actor(hero))
	assert_eq(_run(6).size(), 0)


func test_cancel_stops_the_remaining_impacts_without_a_refund() -> void:
	var def := _burst(1, [1, 10, 20], ActionDef.CLASS_ACTIVE)
	def.cancel_windows = [Vector2i(2, 5)]
	def.cancel_successors = [ActionDef.NO_SUCCESSOR]
	var foes := _arm(def)
	_use(BURST, foes[0])
	assert_eq(_landed(_run(1)).size(), 1)
	assert_eq(host.cancel_action(hero), &"")
	assert_eq(_landed(_run(30)).size(), 0)
	assert_eq(_amount(), 7000)
	assert_eq(host._scheduler.cooldown_ready_tick(hero, BURST), 60)


func test_resource_gain_counts_once_per_impact_not_per_target() -> void:
	for category: StringName in [ActionDef.NORMAL, ActionDef.WEAPON_ACTIVE]:
		var row := _row(&"warrior", {"regen_x100": 0})
		var foes := _arm(_burst(1, [1, 3, 5], category), [Vector2(10, 0), Vector2(20, 0), Vector2(30, 0)])
		var ids: Array[StringName] = []
		assert_true(host.register_class_actions(hero, &"rank_1", ids, row.resource_id, row.capacity_x100,
			row.initial_x100, row.regen_x100, row.regen_interval_ticks, _rule(row)))
		_use(BURST, foes[0])
		assert_eq(_landed(_run(5)).size(), 9, String(category))
		assert_eq(_amount(), 1800, "three impacts, three gains of 600")


func test_traces_are_identical_at_every_playback_speed() -> void:
	var baseline := _trace(1, 60)
	assert_eq(baseline.size(), 36, "18 impacts on two foes")
	for scale: int in [1, 2, 3, 4]:
		for fps: int in [30, 60, 120]:
			assert_eq(_trace(scale, fps), baseline, "%dx at %d fps" % [scale, fps])


## [tick, victim, damage, impact index] of the first 60 fixed steps of an 18-impact cast.
func _trace(scale: int, fps: int) -> Array:
	var foes := _arm(_burst(2, range(2, 38, 2)), [Vector2(10, 0), Vector2(20, 0)])
	_submit(hero, foes[0], BURST)
	var clock := FixedStepAccumulator.new()
	assert_true(clock.set_time_scale(scale, true))
	var trace: Array = []
	var steps := 0
	while steps < 60:
		for i: int in clock.advance(1.0 / float(fps)):
			if steps >= 60:
				break
			for event: SimEvent in _of(host.step().events, SimEvent.ATTACK_HIT):
				trace.append([event.tick, event.other_actor.actor_id, event.applied_damage, event.impact_index])
			steps += 1
	return trace
