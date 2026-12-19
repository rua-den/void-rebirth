extends GutTest
## P0-WP02 through the real host with production loadouts: Slingshot does not spend the active
## on one-hit targets, Wand takes the boss, melee cadence is unchanged.

var _open: bool = true


func _gate() -> bool:
	return _open


func _setup(family: StringName) -> Dictionary:
	var diag := ValidationResult.new()
	var policy := V101W2PlaytestPolicy.create_reward_kit(diag)
	var loadout := policy.compile_loadout(family, 1, AttributeAllocation.new(), [], [], [], diag)
	assert_not_null(loadout, diag.summary())
	var host := SimulationHost.new()
	assert_true(host.start(1, diag, 61, &"char_1", true), diag.summary())
	var player := host.register_actor(loadout.player_spawn(&"char_1", 1, Vector2.ZERO), diag)
	assert_true(host.set_weapon_active_autocast(player, _gate))
	return {"host": host, "player": player, "active": loadout.actions[1]}


func _enemy(host: SimulationHost, profile: StringName, hp: int, pos: Vector2) -> ActorRef:
	var spawn := V101W1BattleContent.enemy_spawn(profile, pos, 1)
	spawn.radius = 1.0
	spawn.profile.base.max_hp = hp
	var diag := ValidationResult.new()
	var ref := host.register_actor(spawn, diag)
	assert_true(diag.is_valid(), diag.summary())
	return ref


func _starts(host: SimulationHost, active: ActionDef, ticks: int) -> Array[int]:
	var out: Array[int] = []
	for _i: int in ticks:
		for event: SimEvent in host.step().events:
			if event.type == SimEvent.ACTION_STARTED and event.action_def_id == active.action_id:
				out.append(event.tick)
	return out


func test_slingshot_holds_on_one_hit_targets_then_cast_on_durable() -> void:
	for family: StringName in [&"slingshot"]:
		var setup := _setup(family)
		var host: SimulationHost = setup.host
		var weak := _enemy(host, &"grunt", 1, Vector2(12.0, 0.0))
		assert_true(host.acquire_target(setup.player, TargetPolicy.any()).equals(weak))
		var early := _starts(host, setup.active, AutoSkillPolicy.HOLD_CAP_TICKS - 5)
		assert_eq(early.size(), 0, "%s does not waste the active on a one-hit target" % family)
		assert_eq(host.equipped_weapon_active_status(setup.player).remaining_ticks, 0, "%s cooldown unspent" % family)
		_enemy(host, &"grunt", 1000000, Vector2(14.0, 0.0))
		var late := _starts(host, setup.active, 5)
		assert_eq(late.size(), 1, "%s casts as soon as a durable target is in range" % family)
		host.stop()


func test_hold_is_capped_so_a_lone_weak_target_is_still_cast_on() -> void:
	var setup := _setup(&"slingshot")
	var host: SimulationHost = setup.host
	var weak := _enemy(host, &"grunt", 1, Vector2(12.0, 0.0))
	assert_true(host.acquire_target(setup.player, TargetPolicy.any()).equals(weak))
	var starts := _starts(host, setup.active, AutoSkillPolicy.HOLD_CAP_TICKS + 30)
	assert_gte(starts.size(), 1, "Never holds forever")
	assert_gte(starts[0], AutoSkillPolicy.HOLD_CAP_TICKS)
	host.stop()


func test_wand_casts_on_the_boss_first() -> void:
	var setup := _setup(&"wand")
	var host: SimulationHost = setup.host
	var grunt := _enemy(host, &"grunt", 1000000, Vector2(10.0, 0.0))
	var boss := _enemy(host, &"hollow_warden", 1000000, Vector2(14.0, 0.0))
	assert_true(host.acquire_target(setup.player, TargetPolicy.any()).equals(grunt), "Nearest is the grunt")
	var boss_hp := host.actor_state(boss).hp()
	var grunt_hp := host.actor_state(grunt).hp()
	var starts := _starts(host, setup.active, 120)
	assert_gte(starts.size(), 1)
	assert_lt(host.actor_state(boss).hp(), boss_hp, "Boss took the active")
	assert_eq(host.actor_state(grunt).hp(), grunt_hp, "Grunt untouched")
	host.stop()


func test_melee_families_still_cast_near_cooldown() -> void:
	for family: StringName in [&"sword", &"gloves"]:
		var setup := _setup(family)
		var host: SimulationHost = setup.host
		var target := _enemy(host, &"grunt", 1000000, Vector2(12.0, 0.0))
		assert_true(host.acquire_target(setup.player, TargetPolicy.any()).equals(target))
		var starts := _starts(host, setup.active, 300)
		assert_gte(starts.size(), 2, "%s keeps casting at cooldown (%s)" % [family, starts])
		assert_lte(starts[1] - starts[0], setup.active.cooldown_ticks + 45)
		host.stop()


func test_busy_pending_slot_at_the_cap_tick_does_not_restart_the_cap() -> void:
	var setup := _setup(&"slingshot")
	var host: SimulationHost = setup.host
	var weak := _enemy(host, &"grunt", 1, Vector2(12.0, 0.0))
	var dummy := _enemy(host, &"grunt", 1000000, Vector2(900.0, 0.0))
	assert_true(host.acquire_target(setup.player, TargetPolicy.any()).equals(weak))
	var cap := AutoSkillPolicy.HOLD_CAP_TICKS
	var since := -1
	host.step()
	since = int(host.get("_autocast_hold_since"))
	while host.tick() - since < cap:
		host.step()
	assert_gte(since, 0, "Holding")
	# The gate runs right before the auto cast; use it to occupy the single pending slot once
	# (an out-of-reach normal on the dummy never kills), so the cap cast sees QUEUE_FULL.
	var normal_id: StringName = host.get("_normal_actions")[setup.player.actor_id]
	var normal: ActionDef = host.get("_bound_actions")[setup.player.actor_id][normal_id]
	var fill := {"once": true}
	assert_true(host.set_weapon_active_autocast(setup.player, func() -> bool:
		if fill.once:
			fill.once = false
			assert_eq(host.get("_scheduler").submit(setup.player, dummy, normal), &"")
		return true))
	host.set("_autocast_hold_since", since)
	var held := int(host.get("_autocast_hold_since"))
	var starts: Array[int] = []
	for event: SimEvent in host.step().events:
		if event.type == SimEvent.ACTION_STARTED and event.action_def_id == setup.active.action_id:
			starts.append(event.tick)
	assert_eq(int(host.get("_autocast_hold_since")), held, "A rejected cap cast keeps the timer")
	assert_eq(starts.size(), 0, "Slot was full at the cap tick")
	starts.append_array(_starts(host, setup.active, 60))
	assert_gte(starts.size(), 1, "Cast retried once the slot frees, not another full cap later")
	assert_lte(starts[0], host.tick())
	host.stop()


func test_hold_timer_resets_on_weapon_rebind_and_on_reopt_in() -> void:
	var setup := _setup(&"slingshot")
	var host: SimulationHost = setup.host
	var weak := _enemy(host, &"grunt", 1, Vector2(12.0, 0.0))
	assert_true(host.acquire_target(setup.player, TargetPolicy.any()).equals(weak))
	for _i: int in 20:
		host.step()
	assert_gte(int(host.get("_autocast_hold_since")), 0, "Holding")
	host.set("_autocast_hold_action", &"some_other_active")
	host.step()
	assert_eq(int(host.get("_autocast_hold_since")), host.tick() - 1, "A different bound active restarts the hold")
	assert_true(host.set_weapon_active_autocast(setup.player, _gate))
	assert_eq(int(host.get("_autocast_hold_since")), -1, "Re-opt-in clears the timer")
	host.stop()
	assert_eq(int(host.get("_autocast_hold_since")), -1, "Stop clears the timer")


func test_closed_gate_clears_the_hold_so_it_cannot_carry_into_the_next_wave() -> void:
	_open = true
	var setup := _setup(&"slingshot")
	var host: SimulationHost = setup.host
	var weak := _enemy(host, &"grunt", 1, Vector2(12.0, 0.0))
	assert_true(host.acquire_target(setup.player, TargetPolicy.any()).equals(weak))
	host.step()
	host.step()
	assert_gte(int(host.get("_autocast_hold_since")), 0, "Holding")
	_open = false
	host.step()
	assert_eq(int(host.get("_autocast_hold_since")), -1, "Closed gate clears the timer")
	_open = true
	host.step()
	assert_eq(int(host.get("_autocast_hold_since")), host.tick() - 1, "Hold restarts from the reopening tick")
	host.stop()


func test_dagger_casts_when_ready_even_on_a_one_hit_target() -> void:
	var setup := _setup(&"dagger")
	var host: SimulationHost = setup.host
	var weak := _enemy(host, &"grunt", 1, Vector2(12.0, 0.0))
	assert_true(host.acquire_target(setup.player, TargetPolicy.any()).equals(weak))
	assert_eq(_starts(host, setup.active, 5).size(), 1, "No hold for Dagger")
	host.stop()
