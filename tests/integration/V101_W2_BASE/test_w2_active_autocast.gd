extends GutTest
## W2 Base weapon-active auto-cast (owner decision 2026-12-19). The decision is made by the host at
## the tick boundary through the same scheduler path as the manual request; no presentation polling.

const OLD: StringName = &"fixture_old"
const WINDOW_TICKS: int = 192
const FAMILIES: Array[StringName] = [&"sword", &"slingshot", &"wand", &"gloves", &"dagger"]
const FRAME_PATTERNS := [
	[1.0 / 60.0],
	[1.0 / 30.0],
	[1.0 / 120.0],
	[1.0 / 60.0, 1.0 / 60.0, 1.0 / 30.0, 1.0 / 15.0, 1.0 / 20.0, 1.0 / 12.0],
]

var _gate_open: bool = true


func _gate() -> bool:
	return _gate_open


func _definition(active: bool) -> ActionDef:
	var out := ActionDef.new()
	out.origin_family_id = OLD
	out.action_id = &"fixture_old_active" if active else &"fixture_old_normal"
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


func _join(host: SimulationHost, team: Combatant.Team, pos: Vector2) -> ActorRef:
	var diag := ValidationResult.new()
	var seed := ActorSpawn.new()
	seed.profile = _profile()
	seed.team = team
	seed.position = pos
	seed.definition_id = &"fixture"
	var normal := _definition(false)
	seed.normal_action_id = normal.action_id
	seed.action_definitions = [normal, _definition(true)]
	if team == Combatant.Team.PLAYER:
		var primary_diag := ValidationResult.new()
		seed.effective_primary = EffectivePrimarySnapshot.from_allocation(
			AttributeAllocation.new(), OLD, OLD, [], primary_diag)
	var actor := host.register_actor(seed, diag)
	assert_true(diag.is_valid(), diag.summary())
	return actor


func _host() -> SimulationHost:
	var host := SimulationHost.new()
	assert_true(host.start(1, ValidationResult.new(), 42, &"char_1", true))
	return host


func _active_starts(result: StepResult) -> Array:
	return result.events.filter(func(event: SimEvent) -> bool:
		return event.type == SimEvent.ACTION_STARTED and event.action_def_id == &"fixture_old_active")


func test_casts_on_first_eligible_tick_and_again_on_first_tick_after_cooldown() -> void:
	_gate_open = true
	var host := _host()
	var player := _join(host, Combatant.Team.PLAYER, Vector2.ZERO)
	var near := _join(host, Combatant.Team.ENEMY, Vector2(30, 0))
	assert_true(host.set_weapon_active_autocast(player, _gate))
	assert_true(host.acquire_target(player, TargetPolicy.any()).equals(near))
	var start_ticks: Array[int] = []
	var rejections := 0
	for _i: int in 120:
		var result := host.step()
		rejections += result.rejections.size()
		for event: SimEvent in _active_starts(result):
			start_ticks.append(event.tick)
	assert_eq(start_ticks, [0, 50, 100] as Array[int], "Cast on the first eligible tick of each cooldown cycle.")
	assert_eq(rejections, 0, "Automatic attempts never surface rejections.")
	host.stop()


func test_not_opted_in_never_casts() -> void:
	var host := _host()
	var player := _join(host, Combatant.Team.PLAYER, Vector2.ZERO)
	var near := _join(host, Combatant.Team.ENEMY, Vector2(30, 0))
	assert_true(host.acquire_target(player, TargetPolicy.any()).equals(near))
	for _i: int in 60:
		assert_eq(_active_starts(host.step()).size(), 0)
	host.stop()


func test_no_target_or_out_of_reach_never_wastes_a_cast_then_casts_when_valid() -> void:
	_gate_open = true
	var host := _host()
	var player := _join(host, Combatant.Team.PLAYER, Vector2.ZERO)
	assert_true(host.set_weapon_active_autocast(player, _gate))
	for _i: int in 5:
		assert_eq(_active_starts(host.step()).size(), 0, "No enemy, no cast.")
	var far := _join(host, Combatant.Team.ENEMY, Vector2(40, 0))
	assert_true(host.acquire_target(player, TargetPolicy.any()).equals(far))
	for _i: int in 5:
		assert_eq(_active_starts(host.step()).size(), 0, "Out of reach, no cast.")
	assert_eq(host.equipped_weapon_active_status(player).remaining_ticks, 0, "Cooldown was never spent.")
	assert_true(host.remove_actor(far))
	var near := _join(host, Combatant.Team.ENEMY, Vector2(30, 0))
	assert_true(host.acquire_target(player, TargetPolicy.any()).equals(near))
	assert_eq(_active_starts(host.step()).size(), 1, "First eligible tick casts.")
	host.stop()


func test_closed_gate_blocks_and_reopening_casts_without_a_catch_up_burst() -> void:
	_gate_open = false
	var host := _host()
	var player := _join(host, Combatant.Team.PLAYER, Vector2.ZERO)
	var near := _join(host, Combatant.Team.ENEMY, Vector2(30, 0))
	assert_true(host.set_weapon_active_autocast(player, _gate))
	assert_true(host.acquire_target(player, TargetPolicy.any()).equals(near))
	for _i: int in 80:
		assert_eq(_active_starts(host.step()).size(), 0, "Closed gate (pause/menu/intermission) never casts.")
	_gate_open = true
	var starts := 0
	for _i: int in 10:
		starts += _active_starts(host.step()).size()
	assert_eq(starts, 1, "One cast, not a backlog.")
	_gate_open = true
	host.stop()


func test_manual_request_and_autocast_never_double_cast_in_one_cycle() -> void:
	_gate_open = true
	var host := _host()
	var player := _join(host, Combatant.Team.PLAYER, Vector2.ZERO)
	var near := _join(host, Combatant.Team.ENEMY, Vector2(30, 0))
	assert_true(host.set_weapon_active_autocast(player, _gate))
	assert_true(host.acquire_target(player, TargetPolicy.any()).equals(near))
	assert_eq(host.request_equipped_weapon_active(player), &"", "Manual request queued first.")
	var starts := 0
	var first := host.step()
	starts += _active_starts(first).size()
	assert_eq(host.request_equipped_weapon_active(player), IntentRejection.ON_COOLDOWN,
		"A manual press after the auto cast is a harmless cooldown rejection.")
	for _i: int in 49:
		starts += _active_starts(host.step()).size()
	assert_eq(starts, 1, "Exactly one cast in the cycle.")
	host.stop()


func test_stop_clears_the_opt_in() -> void:
	_gate_open = true
	var host := _host()
	var player := _join(host, Combatant.Team.PLAYER, Vector2.ZERO)
	assert_true(host.set_weapon_active_autocast(player, _gate))
	host.stop()
	assert_false(host.set_weapon_active_autocast(player, _gate), "A stopped host accepts no opt-in.")


func _new_production_case(family: StringName) -> Dictionary:
	var diag := ValidationResult.new()
	var policy := V101W2PlaytestPolicy.create_reward_kit(diag)
	assert_not_null(policy, diag.summary())
	if policy == null:
		return {}
	var loadout := policy.compile_loadout(family, 1, AttributeAllocation.new(), [], [], [], diag)
	assert_not_null(loadout, diag.summary())
	if loadout == null or loadout.actions.size() < 2:
		return {}
	var host := SimulationHost.new()
	assert_true(host.start(1, diag, 61, &"char_1", true), diag.summary())
	var player := host.register_actor(loadout.player_spawn(&"char_1", 1, Vector2.ZERO), diag)
	var enemy := V101W1BattleContent.enemy_spawn(&"grunt", Vector2(24.0, 0.0), 1)
	enemy.radius = 1.0
	enemy.profile.base.max_hp = 1000000
	var target := host.register_actor(enemy, diag)
	assert_true(diag.is_valid() and not player.is_none() and not target.is_none(), diag.summary())
	assert_true(host.set_weapon_active_autocast(player, _gate))
	assert_true(host.acquire_target(player, TargetPolicy.any()).equals(target))
	return {"host": host, "player": player, "active": loadout.actions[1], "normal": loadout.actions[0]}


func _fingerprint(host: SimulationHost, result: StepResult) -> String:
	var actors: Array[String] = []
	for body: CombatantSnapshot in host.snapshot().actors:
		actors.append("%d:%d:%s" % [body.actor.actor.actor_id, body.actor.hp, body.actor.position])
	var events: Array[String] = []
	for event: SimEvent in result.events:
		events.append("%d:%s:%d:%d:%s:%s" % [event.tick, event.type, event.actor.actor_id,
			event.impact_index, event.action_def_id, str(event.applied_damage)])
	return "%d|%s|%s|%d" % [host.tick(), ";".join(actors), ";".join(events), result.rejections.size()]


func _run_cell(family: StringName, speed: int, pattern: Array) -> Array[String]:
	_gate_open = true
	var setup := _new_production_case(family)
	if setup.is_empty():
		return []
	var host: SimulationHost = setup.host
	var active: ActionDef = setup.active
	var trace: Array[String] = []
	var starts := {"n": 0}
	host.stepped.connect(func(result: StepResult) -> void:
		for event: SimEvent in result.events:
			if event.type == SimEvent.ACTION_STARTED and event.action_def_id == active.action_id:
				starts["n"] = int(starts["n"]) + 1
		trace.append(_fingerprint(host, result)))
	var adapter := SimulationClockAdapter.new()
	adapter.bind_host(host)
	assert_true(adapter.set_time_scale(speed, true))
	var frame := 0
	while host.tick() < WINDOW_TICKS and frame < 10000:
		adapter.advance_frame(pattern[frame % pattern.size()])
		frame += 1
	assert_eq(host.tick(), WINDOW_TICKS)
	assert_gt(int(starts["n"]), 0, "%s auto-cast fired at least once" % family)
	host.stop()
	adapter.free()
	return trace


func test_autocast_traces_match_across_cadence_and_speed_for_every_family() -> void:
	for family: StringName in FAMILIES:
		var reference := _run_cell(family, 1, FRAME_PATTERNS[0])
		assert_eq(reference.size(), WINDOW_TICKS, "%s reference trace" % family)
		for speed: int in [1, 2, 3, 4]:
			for pattern: Array in FRAME_PATTERNS:
				assert_eq(_run_cell(family, speed, pattern), reference, "%s at %dx" % [family, speed])


func test_in_flight_normal_is_never_cancelled_the_active_queues_behind_it() -> void:
	_gate_open = true
	var setup := _new_production_case(&"sword")
	if setup.is_empty():
		return
	var host: SimulationHost = setup.host
	var normal: ActionDef = setup.normal
	var active: ActionDef = setup.active
	assert_eq(host.submit_attack(AttackIntent.create(1, setup.player, host.snapshot().actors[1].actor.actor, normal.action_id)), &"")
	var normal_end := -1
	var active_start := -1
	var cancelled := 0
	for _i: int in 90:
		var result := host.step()
		for event: SimEvent in result.events:
			if event.type == SimEvent.ACTION_CANCELLED:
				cancelled += 1
			if event.type == SimEvent.ACTION_STARTED and event.action_def_id == normal.action_id and normal_end < 0:
				normal_end = event.end_tick
			if event.type == SimEvent.ACTION_STARTED and event.action_def_id == active.action_id and active_start < 0:
				active_start = event.tick
	assert_eq(cancelled, 0)
	assert_gt(normal_end, 0)
	assert_true(active_start >= normal_end, "Active starts at the action boundary, not during the normal.")
	host.stop()


func _one_hit_enemy(host: SimulationHost) -> ActorRef:
	var enemy := V101W1BattleContent.enemy_spawn(&"grunt", Vector2(24.0, 0.0), 1)
	enemy.radius = 1.0
	enemy.profile.base.max_hp = 1
	var diag := ValidationResult.new()
	var ref := host.register_actor(enemy, diag)
	assert_true(diag.is_valid(), diag.summary())
	return ref


## Regression for the rendered Tester FAIL: with the real controller starting a normal every
## cooldown and one-hit targets, the active must still cast at cooldown cadence, not once per
## many cycles because a normal kept taking the slot (or killing the queued target).
## Dagger/Slingshot are deliberately excluded: P0-WP02 holds them off one-hit targets (see V101_LOOP_AUTOSKILL).
func test_active_keeps_cooldown_cadence_against_one_hit_targets_with_a_real_controller() -> void:
	_gate_open = true
	for family: StringName in [&"sword", &"gloves"]:
		var diag := ValidationResult.new()
		var policy := V101W2PlaytestPolicy.create_reward_kit(diag)
		var loadout := policy.compile_loadout(family, 1, AttributeAllocation.new(), [], [], [], diag)
		assert_not_null(loadout, diag.summary())
		if loadout == null:
			return
		var host := SimulationHost.new()
		assert_true(host.start(1, diag, 61, &"char_1", true), diag.summary())
		var player := host.register_actor(loadout.player_spawn(&"char_1", 1, Vector2.ZERO), diag)
		var controller := WarriorController.create(player, Vector2.ZERO, null, diag, true)
		assert_not_null(controller, diag.summary())
		host.add_source(controller)
		assert_true(host.set_weapon_active_autocast(player, _gate))
		var active: ActionDef = loadout.actions[1]
		var normal_id: StringName = loadout.actions[0].action_id
		var starts: Array[int] = []
		var normals := 0
		var alive: ActorRef = _one_hit_enemy(host)
		for _i: int in 1000:
			var body := host.actor_state(alive)
			if body == null or not body.is_alive():
				alive = _one_hit_enemy(host)
			var result := host.step()
			for event: SimEvent in result.events:
				if event.type == SimEvent.ACTION_STARTED and event.actor.equals(player):
					if event.action_def_id == active.action_id:
						starts.append(event.tick)
					elif event.action_def_id == normal_id:
						normals += 1
		assert_gte(starts.size(), 3, "%s cast the active repeatedly (%s)" % [family, starts])
		assert_gt(normals, 0, "%s still attacks normally" % family)
		for i: int in range(1, starts.size()):
			assert_lte(starts[i] - starts[i - 1], active.cooldown_ticks + 45,
				"%s active gap stays near its cooldown (%s)" % [family, starts])
		host.stop()
