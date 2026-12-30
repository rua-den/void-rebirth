extends "res://tests/integration/V101_LOOP_DIRECTOR/loop_rig.gd"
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
		if custom.category == ActionDef.NORMAL:
			spawn.action_definitions = [custom]
			spawn.normal_action_id = custom.action_id
		else:
			spawn.action_definitions = [normal,custom]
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

func test_authored_charger_travel_keeps_line_until_actual_contact() -> void:
	var host := _host()
	var b := _spawn(host,Combatant.Team.PLAYER,Vector2.ZERO,false,10000)
	var spawn := EnemyArchetypeContent.spawn(&"area_06",&"charger",Vector2(-200,0),1)
	var diag := ValidationResult.new()
	var a := host.register_actor(spawn,diag)
	assert_true(diag.is_valid(),diag.summary())
	assert_eq(host.request_scripted_action(a,b,&"v101_charger_charge"), &"")
	var start := host.step()
	assert_eq(start.events.size(),1)
	if start.events.is_empty():
		host.stop()
		return
	var due: int = start.events[0].area_impact_tick
	_advance(host,due)
	assert_eq(_current(host).areas[0].kind,&"warning")
	host.step()
	var state := _current(host)
	assert_eq(state.areas.size(),1)
	if not state.areas.is_empty():
		assert_eq(state.areas[0].kind,&"dash_travel")
		assert_eq(state.areas[0].area_shape, CombatVisualProjection._area_values(start.events[0].area_shape))
	assert_eq(state.actions[0].phase,&"travel")
	var hit_tick := -1
	for i: int in 90:
		var result := host.step()
		for event: SimEvent in result.events:
			if event.type == SimEvent.ATTACK_HIT and event.actor.equals(a):
				hit_tick = event.tick
		if hit_tick >= 0:
			break
	assert_gt(hit_tick,due)
	assert_eq(_current(host).areas.size(),0)
	host.stop()


func test_piercing_remains_current_across_a_real_first_contact() -> void:
	var host := _host()
	var def := _def(true)
	def.action_id = &"fixture_pierce"
	def.cooldown_group = def.action_id
	def.category = ActionDef.WEAPON_ACTIVE
	def.projectile_collision = ActionDef.FIRST_ELIGIBLE_CONTACT
	def.projectile_travel_limit_units = 120.0
	def.projectile_contact_limit = 3
	var a := _spawn(host,Combatant.Team.ENEMY,Vector2.ZERO,true,1000,0,300,def)
	var b := _spawn(host,Combatant.Team.PLAYER,Vector2(30,0),false,1000)
	var c := _spawn(host,Combatant.Team.PLAYER,Vector2(60,0),false,1000)
	assert_eq(host.request_scripted_action(a,b,def.action_id),&"")
	_advance(host,13)
	var ids: Array = _current(host).flights.map(func(row: Dictionary): return row.action_instance_id)
	assert_eq(ids.size(),1)
	var hit_count := 0
	for i: int in 45:
		var result := host.step()
		for event: SimEvent in result.events:
			if event.type == SimEvent.ATTACK_HIT:
				hit_count += 1
				if hit_count == 1:
					assert_true(event.projectile_continues)
					assert_eq(_current(host).flights.map(func(row: Dictionary): return row.action_instance_id),ids)
	assert_eq(hit_count,2)
	assert_lt(host.actor_state(b).hp(),1000)
	assert_lt(host.actor_state(c).hp(),1000)
	assert_eq(_current(host).flights.size(),0)
	host.stop()


func test_multihit_reads_remaining_ordinal_without_fabricating_area() -> void:
	var host := _host()
	var def := _def(false)
	def.impact_offsets = [12,18,24]
	var a := _spawn(host,Combatant.Team.PLAYER,Vector2.ZERO,false,1000,0,300,def)
	var b := _spawn(host,Combatant.Team.ENEMY,Vector2(20,0),false,1000)
	assert_eq(host.submit_attack(AttackIntent.create(1,a,b)),&"")
	_advance(host,13)
	var first := _current(host)
	assert_eq(first.actions.size(),1)
	if not first.actions.is_empty():
		assert_eq(first.actions[0].next_impact_index,1)
		assert_eq(first.actions[0].next_release_tick,18)
		assert_eq(first.actions[0].phase,&"windup")
	assert_eq(first.areas.size(),0)
	_advance(host,19)
	var second := _current(host)
	assert_eq(second.actions[0].next_impact_index,2)
	assert_eq(second.actions[0].next_release_tick,24)
	_advance(host,25)
	assert_eq(_current(host).actions[0].phase,&"recovery")
	assert_eq(_current(host).actions[0].next_release_tick,-1)
	host.stop()


func test_authored_collapse_current_and_future_use_same_boundary_as_ordinary_snapshot() -> void:
	var host := _host()
	var a := _spawn(host,Combatant.Team.PLAYER,Vector2.ZERO,false,10000)
	var spawn := AreaBossContent.spawn(&"herald_of_the_void",Vector2(60,0),1)
	var diag := ValidationResult.new()
	var b := host.register_actor(spawn,diag)
	assert_true(diag.is_valid(),diag.summary())
	assert_eq(host.request_scripted_action(b,a,FrontierCombatContent.COLLAPSE),&"")
	for i: int in 80:
		host.step()
		var normal := host.snapshot()
		var state := _current(host)
		assert_eq(state.collapse_shape, CombatVisualProjection.current_shape(normal.collapse_shape))
		assert_eq(state.collapse_future_shape, CombatVisualProjection.current_shape(normal.collapse_future_shape))
	assert_false(_current(host).collapse_shape.is_empty())
	assert_false(_current(host).collapse_future_shape.is_empty())
	assert_true(host.remove_actor(b))
	assert_eq(_current(host).collapse_shape,{})
	host.stop()


func test_facade_scope_paused_and_stale_prime() -> void:
	if not _guard():
		return
	var game := _fresh(AreaCatalog.live(),30)
	assert_eq(game.snapshot_visual_state().status,&"unavailable")
	_start(game)
	for i: int in 30:
		game.step()
	assert_true(game.set_paused(true).accepted)
	var cues := game.snapshot_visual_state()
	var current := game.snapshot(true)
	assert_eq(cues.status,&"ok")
	assert_eq(cues.next_tick,current.tick)
	assert_true(game.prime_current_visual_projection(current,cues))
	for pair: Array in [["attempt_id",cues.attempt_id+1],["character_id",&"wrong"],["generation",cues.generation+1],["next_tick",cues.next_tick+1]]:
		var stale := cues.duplicate()
		stale[pair[0]] = pair[1]
		assert_false(game.prime_current_visual_projection(current,stale))
	assert_true(game.set_paused(false).accepted)
	game.step()
	assert_false(game.prime_current_visual_projection(current,cues))


func test_ember_charge_retains_actual_post_release_travel_and_live_zone() -> void:
	var host := _host()
	var a := _spawn(host,Combatant.Team.PLAYER,Vector2.ZERO,false,10000)
	var diag := ValidationResult.new()
	var b := host.register_actor(AreaBossContent.spawn(&"ember_khan",Vector2(-180,0),1),diag)
	assert_true(diag.is_valid(),diag.summary())
	assert_eq(host.request_scripted_action(b,a,&"v101_ember_khan_charge"),&"")
	var started := host.step()
	assert_eq(started.events.size(),1)
	if started.events.is_empty():
		host.stop()
		return
	var due: int = started.events[0].area_impact_tick
	_advance(host,due+2)
	var state := _current(host)
	assert_eq(state.areas.size(),1)
	if not state.areas.is_empty():
		assert_eq(state.areas[0].kind,&"zone")
	assert_eq(state.actions.size(),1)
	if not state.actions.is_empty():
		var row: Dictionary = state.actions[0]
		assert_eq(row.phase,&"travel")
		assert_eq(row.travel_kind,&"area_dash")
		assert_true(row.travel_endpoint_known)
		assert_gt(row.actor_position.distance_to(row.lunge_origin),0.0)
		assert_gt(row.actor_position.distance_to(row.lunge_endpoint),0.0)
	host.stop()


func test_assassin_adaptive_leg_does_not_invent_a_committed_endpoint() -> void:
	var host := _host()
	var compiled := ClassSkillCompiler.compile(&"assassin",&"assassin_blade_dance",1,&"dagger")
	assert_true(compiled.accepted,String(compiled.reason))
	if not compiled.accepted:
		host.stop()
		return
	var a := _spawn(host,Combatant.Team.PLAYER,Vector2.ZERO,false,1000,8,300,compiled.action)
	var b := _spawn(host,Combatant.Team.ENEMY,Vector2(60,0),false,1000,8)
	_spawn(host,Combatant.Team.ENEMY,Vector2(80,30),false,1000,8)
	assert_true(host.register_class_actions(a,&"rank_1",[&"assassin_blade_dance"],&"energy",10000,10000,0,30))
	assert_eq(host.submit_attack(AttackIntent.create(1,a,b,&"assassin_blade_dance")),&"")
	_advance(host,5)
	var state := _current(host)
	assert_eq(state.actions.size(),1)
	if not state.actions.is_empty():
		var row: Dictionary = state.actions[0]
		assert_eq(row.phase,&"travel")
		assert_eq(row.travel_kind,&"target_leg")
		assert_false(row.travel_endpoint_known)
		assert_false(row.has("lunge_endpoint"))
		assert_gt(row.actor_position.distance_to(row.lunge_origin),0.0)
	host.stop()
