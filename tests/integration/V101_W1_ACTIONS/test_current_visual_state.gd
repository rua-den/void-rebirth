extends GutTest
## Actual existing host, with typed attempt explicitly selected by composition.
## Domain-host current visual snapshot; no presentation replay.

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



func _spawn(host: SimulationHost, team: Combatant.Team, pos: Vector2,
		projectile: bool = false, hp: int = 300, radius: float = 0.0,
		projectile_velocity: float = 300.0, custom: ActionDef = null, death: ActionDef = null) -> ActorRef:
	var base := StatBlock.create(hp, 132, 32)
	base.magic_atk = 100
	base.magic_def = 15
	base.attack_speed = 10000
	base.cast_speed = 10000
	base.projectile_speed = 10000
	base.move_speed = 120.0
	var spawn := ActorSpawn.new()
	spawn.profile = ClassStatProfile.create(&"fixture", &"w1", base, StatBlock.new())
	spawn.definition_id = &"fixture"
	spawn.team = team
	spawn.position = pos
	spawn.radius = radius
	var normal := _def(projectile)
	if projectile:
		normal.projectile_speed_units_s = projectile_velocity
	var third := normal.duplicate_def()
	third.action_id = &"fixture_third_variant"
	third.windup_ticks = 3
	third.coefficient_bps = 15000
	spawn.action_definitions = [normal, third]
	spawn.normal_action_id = normal.action_id
	if custom != null:
		spawn.action_definitions = [custom]
		spawn.normal_action_id = custom.action_id
	spawn.death_action = death
	var diag := ValidationResult.new()
	var actor := host.register_actor(spawn, diag)
	assert_true(diag.is_valid(), diag.summary())
	return actor


func _host() -> SimulationHost:
	var host := SimulationHost.new()
	assert_true(host.start(1, ValidationResult.new(), 9, &"char_1", true))
	return host


func _advance(host: SimulationHost, end_exclusive: int) -> void:
	while host.tick() < end_exclusive:
		host.step()



func _current(host: SimulationHost) -> Dictionary:
	if not host.has_method("snapshot_visual_state"):
		assert_true(false, "current visual state API absent")
		return {}
	return host.call("snapshot_visual_state")


func test_current_wand_and_retired_caster() -> void:
	var host := _host()
	var a := _spawn(host, Combatant.Team.PLAYER, Vector2.ZERO, true)
	var b := _spawn(host, Combatant.Team.ENEMY, Vector2(90, 0))
	assert_eq(host.submit_attack(AttackIntent.create(1, a, b)), &"")
	var start := host.step()
	var row := _current(host)
	if row.is_empty():
		host.stop()
		return
	assert_eq(row.status, &"ok")
	assert_eq(row.next_tick, 1)
	assert_eq(row.resolved_tick, 0)
	assert_eq(row.actions.size(), 1)
	assert_eq(row.actions[0].phase, &"windup")
	assert_eq(row.actions[0].action_instance_id, start.events[0].action_sequence)
	assert_eq(row.flights.size(), 0)
	assert_eq(row, _current(host))
	_advance(host, 12)
	var release := host.step()
	row = _current(host)
	assert_eq(row.actions[0].phase, &"recovery")
	assert_eq(row.flights.size(), 1)
	assert_eq(row.flights[0].action_instance_id, release.events[0].action_sequence)
	assert_eq(row.flights[0].trajectory, release.events[0].trajectory)
	assert_true(row.is_read_only())
	assert_true(row.flights.is_read_only())
	assert_true(row.flights[0].is_read_only())
	assert_true(row.flights[0].trajectory.is_read_only())
	assert_false(row.flights[0].has("event_id"))
	assert_true(host.remove_actor(a))
	_advance(host, 22)
	row = _current(host)
	assert_eq(row.flights.size(), 1)
	assert_eq(row.actions.size(), 0)
	assert_eq(row.flights[0].guided_segment[1], Vector2(45, 0))
	_advance(host, 30)
	assert_eq(_current(host).flights.size(), 1)
	host.step()
	assert_eq(_current(host).flights.size(), 0)
	assert_eq(host.actor_state(b).hp(), 215)
	host.stop()
	assert_eq(_current(host).status, &"unavailable")


func test_busy_scope_cancel_and_retry() -> void:
	var host := _host()
	var a := _spawn(host, Combatant.Team.PLAYER, Vector2.ZERO)
	var b := _spawn(host, Combatant.Team.ENEMY, Vector2(20, 0))
	assert_eq(host.submit_attack(AttackIntent.create(1,a,b)), &"")
	var unsafe: Array = []
	host.stepped.connect(func(_result: StepResult) -> void:
		unsafe.append(_current(host)))
	host.step()
	if not host.has_method("snapshot_visual_state"):
		host.stop()
		return
	assert_eq(unsafe[0].status, &"unavailable")
	_advance(host, 5)
	assert_eq(host.cancel_action(a), &"")
	assert_eq(_current(host).actions.size(), 0)
	assert_true(host.start(2, ValidationResult.new(), 22, &"char_2", true))
	assert_eq(_current(host).attempt_id, 22)
	assert_eq(_current(host).resolved_tick, -1)
	assert_eq(_current(host).actions.size(), 0)
	host.stop()


func _run_trace(observe: bool) -> Array:
	var host := _host()
	var a := _spawn(host, Combatant.Team.PLAYER, Vector2.ZERO, true)
	var b := _spawn(host, Combatant.Team.ENEMY, Vector2(90, 0), false, 1000)
	var trace: Array = []
	for i: int in 150:
		if i % 30 == 0:
			host.submit_attack(AttackIntent.create(i+1,a,b))
		var result := host.step()
		if observe:
			var current := _current(host)
			if current.is_empty():
				break
			assert_eq(current, _current(host))
		for event: SimEvent in result.events:
			trace.append([event.event_id,event.tick,event.type,event.action_sequence,event.applied_damage,event.trajectory])
		trace.append(host.actor_state(b).hp())
	host.stop()
	return trace


func test_current_read_vs_no_read_ordered_events_hp() -> void:
	assert_eq(_run_trace(true), _run_trace(false))

func _area(with_zone: bool) -> ActionDef:
	var def := _def(false)
	def.action_id = &"fixture_burst"
	def.cooldown_group = def.action_id
	def.windup_ticks = 30
	def.recovery_ticks = 1
	def.cooldown_ticks = 60
	def.delivery_kind = ActionDef.INSTANT
	def.range_units = 90.0
	def.area_shape = ImpactShape.circle(Vector2.ZERO, 65.0).repeated(PackedVector2Array([Vector2.ZERO, Vector2(10, 0)]))
	def.area_max_targets = 2
	def.cancel_windows = []
	if with_zone:
		def.area_zone_duration_ticks = 60
		def.area_zone_pulse_interval_ticks = 30
		def.area_zone_coefficient_bps = 1000
	return def


func test_warning_zone_final_pulse_and_detached_shape() -> void:
	var host := _host()
	var def := _area(true)
	var a := _spawn(host, Combatant.Team.ENEMY, Vector2.ZERO, false, 1000, 0, 300, def)
	var b := _spawn(host, Combatant.Team.PLAYER, Vector2(20, 0), false, 1000)
	assert_eq(host.submit_attack(AttackIntent.create(1,a,b)), &"")
	var start := host.step()
	var state := _current(host)
	assert_eq(state.areas.size(), 1)
	if state.areas.is_empty():
		host.stop()
		return
	var warning: Dictionary = state.areas[0]
	assert_eq(warning.kind, &"warning")
	assert_eq(warning.area_shape, CombatVisualProjection._area_values(start.events[0].area_shape))
	var changed: PackedVector2Array = warning.area_shape.offsets
	changed[0] = Vector2(1000,1000)
	assert_eq(_current(host).areas[0].area_shape.offsets[0], Vector2.ZERO)
	_advance(host, 30)
	host.step()
	state = _current(host)
	assert_eq(state.areas.size(), 1)
	assert_eq(state.areas[0].kind, &"zone")
	assert_eq(state.areas[0].zone_start_tick, 30)
	assert_eq(state.areas[0].zone_end_tick_inclusive, 90)
	assert_eq(state.areas[0].zone_pulse_count, 0)
	_advance(host, 61)
	assert_eq(_current(host).areas[0].zone_pulse_count, 1)
	_advance(host, 90)
	assert_eq(_current(host).areas.size(), 1)
	var final := host.step()
	assert_eq(final.events.filter(func(e: SimEvent) -> bool: return e.type == SimEvent.ATTACK_HIT).size(), 1)
	assert_eq(_current(host).areas.size(), 0)
	host.stop()


func test_detached_warning_survives_real_death_and_lands_once() -> void:
	var host := _host()
	var death := _area(false)
	death.area_shape = ImpactShape.circle(Vector2.ZERO,65)
	var a := _spawn(host, Combatant.Team.PLAYER, Vector2.ZERO, false, 1000)
	var b := _spawn(host, Combatant.Team.ENEMY, Vector2(20,0), false, 100, 0, 300, null, death)
	assert_eq(host.submit_attack(AttackIntent.create(1,a,b)), &"")
	_advance(host, 13)
	assert_null(host.actor_state(b))
	var state := _current(host)
	assert_eq(state.areas.size(),1)
	if state.areas.is_empty():
		host.stop()
		return
	assert_eq(state.areas[0].kind, &"detached_warning")
	assert_true(state.areas[0].area_detached)
	assert_eq(state.areas[0].actor_id,b.actor_id)
	assert_eq(state.areas[0].area_shape.center,Vector2(20,0))
	var due: int = state.areas[0].area_impact_tick
	_advance(host, due)
	assert_eq(_current(host).areas.size(),1)
	var hp := host.actor_state(a).hp()
	host.step()
	assert_lt(host.actor_state(a).hp(),hp)
	assert_eq(_current(host).areas.size(),0)
	host.stop()


func test_guided_current_segment_matches_actual_snapshot() -> void:
	var host := _host()
	var def := _def(true)
	def.projectile_collision = &""
	def.projectile_guidance = ActionDef.TRACK_LOCKED_TARGET
	var a := _spawn(host,Combatant.Team.PLAYER,Vector2.ZERO,true,1000,0,300,def)
	var b := _spawn(host,Combatant.Team.ENEMY,Vector2(90,0),false,1000)
	assert_eq(host.submit_attack(AttackIntent.create(1,a,b)), &"")
	_advance(host,13)
	assert_eq(host.submit_move(MoveIntent.toward_point(1,b,Vector2(90,50),0.0)), &"")
	_advance(host,17)
	var state := _current(host)
	assert_eq(state.flights.size(),1)
	if state.flights.is_empty():
		host.stop()
		return
	var row: Dictionary = state.flights[0]
	assert_eq(row.trajectory.guidance, ActionDef.TRACK_LOCKED_TARGET)
	assert_eq(row.due_tick,row.trajectory.expiry_tick)
	assert_eq(row.guided_segment, host.snapshot(true).guided_projectiles[row.action_instance_id])
	_advance(host,row.due_tick+1)
	assert_eq(_current(host).flights.size(),0)
	host.stop()


func test_fan_uses_actual_admitted_ordinals_and_trajectory() -> void:
	var host := _host()
	var def := _def(true)
	def.projectile_collision = ActionDef.FIRST_ELIGIBLE_CONTACT
	def.projectile_travel_limit_units = 120.0
	def.projectile_fan_degrees = [-20.0,0.0,20.0]
	var a := _spawn(host,Combatant.Team.PLAYER,Vector2.ZERO,true,1000,0,300,def)
	var b := _spawn(host,Combatant.Team.ENEMY,Vector2(90,0),false,1000)
	assert_eq(host.submit_attack(AttackIntent.create(1,a,b)), &"")
	_advance(host,12)
	var events := host.step().events
	var state := _current(host)
	assert_eq(state.flights.size(),3)
	assert_eq(events.size(),3)
	if state.flights.size() != 3 or events.size() != 3:
		host.stop()
		return
	for i: int in 3:
		var row: Dictionary = state.flights[i]
		assert_eq(row.fan_index,i)
		assert_eq(row.action_instance_id,events[i].action_sequence)
		assert_eq(row.trajectory,events[i].trajectory)
		assert_eq(row.trajectory.contact_policy,ActionDef.FIRST_ELIGIBLE_CONTACT)
	_advance(host,55)
	assert_eq(_current(host).flights.size(),0)
	host.stop()


func test_overflow_is_atomic_and_never_a_fake_empty_ok() -> void:
	var host := _host()
	# Deliberate structural boundary, not a legal playthrough. Never step malformed storage.
	var delivery: ActionDelivery = host.get("_delivery")
	var over: Dictionary = {}
	for i: int in ActionDelivery.MAX_FLIGHTS + 1:
		over[i] = null
	delivery.set("_flights",over)
	var state := _current(host)
	assert_eq(state.status,&"overflow")
	assert_eq(state.actions.size(),0)
	assert_eq(state.areas.size(),0)
	assert_eq(state.flights.size(),0)
	assert_eq(state.attempt_id,9)
	assert_eq(delivery.flight_count(),4097)
	delivery.set("_flights",{})
	host.stop()
