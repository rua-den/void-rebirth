extends "res://tests/unit/V101_LOOP_RESOURCE/resource_case.gd"
## V101-D75: the weapon active status says `queued` only while a pressed request waits.

const WEAPON: StringName = &"weapon"


## A busy hero (a long normal) with a weapon active of its own family and one foe.
func _open_busy(autocast: bool = false) -> ActorRef:
	_start_host()
	var weapon := _action(WEAPON, ActionDef.WEAPON_ACTIVE)
	weapon.cooldown_ticks = 100
	var long := _action(&"long")
	long.recovery_ticks = 20
	var diag := ValidationResult.new()
	var allocation := AttributeAllocation.new()
	var base := StatBlock.create(1000, 100, 0)
	base.attack_speed = 10000
	base.cast_speed = 10000
	base.projectile_speed = 10000
	var spawn := ActorSpawn.new()
	spawn.profile = ClassStatProfile.create(&"fixture", &"w3", base, StatBlock.new())
	spawn.definition_id = &"fixture"
	spawn.team = Combatant.Team.PLAYER
	spawn.action_definitions = [_action(&"strike"), weapon, long]
	spawn.normal_action_id = &"strike"
	spawn.effective_primary = EffectivePrimarySnapshot.from_allocation(allocation, &"sword", &"sword", [], diag)
	hero = host.register_actor(spawn, diag)
	assert_true(diag.is_valid(), diag.summary())
	var foe := _foe(Vector2(30, 0))
	host.acquire_target(hero, TargetPolicy.any())
	_submit(hero, foe, &"long")
	host.step()
	if autocast:
		assert_true(host.set_weapon_active_autocast(hero, func() -> bool: return true))
		host.step()
	return foe


func _status() -> Dictionary:
	return host.equipped_weapon_active_status(hero)


func _started(result: StepResult) -> bool:
	return result.events.any(func(event: SimEvent) -> bool:
		return event.type == SimEvent.ACTION_STARTED and event.action_def_id == WEAPON)


func test_a_press_is_queued_until_the_cast_starts() -> void:
	_open_busy()
	assert_false(_status().queued)
	assert_eq(host.request_equipped_weapon_active(hero), &"")
	assert_true(_status().queued)
	var started := false
	for i: int in 30:
		if _started(host.step()):
			started = true
			break
		assert_true(_status().queued, "tick %d" % host.tick())
	assert_true(started)
	assert_false(_status().queued)
	assert_gt(_status().remaining_ticks, 0)


func test_a_press_whose_target_dies_is_dropped() -> void:
	var foe := _open_busy()
	assert_eq(host.request_equipped_weapon_active(hero), &"")
	assert_true(host.remove_actor(foe))
	for i: int in 30:
		assert_false(_started(host.step()))
	assert_false(_status().queued)
	assert_eq(_status().remaining_ticks, 0, "no cooldown")


func test_an_automatic_request_is_not_queued_and_a_press_over_it_is() -> void:
	_open_busy(true)
	assert_eq(host._scheduler.pending_category(hero), ActionDef.WEAPON_ACTIVE)
	assert_false(_status().queued)
	assert_eq(host.request_equipped_weapon_active(hero), &"")
	assert_true(_status().queued)
	for i: int in 3:
		host.step()
		assert_true(_status().queued, "the auto-caster leaves it")


func test_other_requests_and_refused_presses_are_not_queued() -> void:
	var foe := _open_busy()
	_submit(hero, foe, &"strike")
	assert_false(_status().queued, "a controller request")
	assert_eq(host.request_equipped_weapon_active(hero), ActionScheduler.QUEUE_FULL)
	assert_false(_status().queued)
	foe = _open_busy()
	_submit(hero, foe, WEAPON)
	assert_false(_status().queued, "not a press")
