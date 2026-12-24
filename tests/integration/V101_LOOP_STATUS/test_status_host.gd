extends "res://tests/unit/V101_LOOP_RESOURCE/resource_case.gd"
## V101-D53 through the real typed host. Every action and actor is synthetic. "Tick T" is
## the step on which the applying hit landed.

const HEX: StringName = &"hex"
const CLAW: StringName = &"claw"
const SPEED := 600.0  # ten units per tick


func _hex(list: Array, id: StringName = HEX) -> ActionDef:
	var def := _action(id)
	def.statuses.assign(list)
	return def


func _status(id: StringName, magnitude: int, duration: int) -> StatusDef:
	return StatusDef.create(id, magnitude, duration)


func _body(team: Combatant.Team, position: Vector2, actions: Array[ActionDef], hp: int = 1000,
		definition: StringName = &"fixture", physical_def: int = 0, magic_def: int = 0,
		magic_atk: int = 100, rows: Array[TypedStatContribution] = [],
		primary: EffectivePrimarySnapshot = null) -> ActorRef:
	var base := StatBlock.create(hp, 100, physical_def)
	base.magic_atk = magic_atk
	base.magic_def = magic_def
	base.attack_speed = 10000
	base.cast_speed = 10000
	base.projectile_speed = 10000
	base.move_speed = SPEED
	var spawn := ActorSpawn.new()
	spawn.profile = ClassStatProfile.create(&"fixture", &"w3", base, StatBlock.new())
	spawn.definition_id = definition
	spawn.team = team
	spawn.position = position
	spawn.action_definitions = actions
	spawn.normal_action_id = actions[0].action_id
	spawn.typed_contributions = rows
	spawn.effective_primary = primary
	var diag := ValidationResult.new()
	var actor := host.register_actor(spawn, diag)
	assert_true(diag.is_valid(), diag.summary())
	return actor


func _claw(list: Array = []) -> ActionDef:
	var def := _hex(list, CLAW)
	def.origin_family_id = &"claw"
	return def


## A hero whose extra actions are `actions` and one foe at (30, 0).
func _duel(actions: Array, foe_claw: Array = [], foe_definition: StringName = &"fixture",
		physical_def: int = 0, foe_hp: int = 1000) -> ActorRef:
	_start_host()
	var list: Array[ActionDef] = [_action(&"strike")]
	list.append_array(actions)
	hero = _body(Combatant.Team.PLAYER, Vector2.ZERO, list)
	var claws: Array[ActionDef] = [_claw()]
	if not foe_claw.is_empty():
		var extra := _claw(foe_claw)
		extra.action_id = &"venom"
		extra.cooldown_group = &"venom"
		claws.append(extra)
	return _body(Combatant.Team.ENEMY, Vector2(30, 0), claws, foe_hp, foe_definition, physical_def)


func _foe_uses(foe: ActorRef, id: StringName) -> StepResult:
	_submit(foe, hero, id)
	return host.step()


## One step with `actor` walking away; returns the distance it covered.
func _walk(actor: ActorRef, events: Array[SimEvent] = []) -> float:
	var before: Vector2 = host.actor_snapshot(actor).actor.position
	_sequence += 1
	assert_eq(host.submit_move(MoveIntent.toward_point(_sequence, actor, before + Vector2(0, 1000), 0.0)), &"")
	events.append_array(host.step().events)
	return snappedf(before.distance_to(host.actor_snapshot(actor).actor.position), 0.001)


func _magnitude(actor: ActorRef, id: StringName) -> int:
	return host.actor_statuses(actor).get(id, {}).get("magnitude_bps", -1)


func _expires(actor: ActorRef, id: StringName) -> int:
	return host.actor_statuses(actor).get(id, {}).get("expires_tick", -1)


func _of(result: StepResult, type: StringName) -> Array:
	return result.events.filter(func(event: SimEvent) -> bool: return event.type == type)


## Events of the next `ticks` steps.
func _run(ticks: int) -> Array[SimEvent]:
	var events: Array[SimEvent] = []
	for i: int in ticks:
		events.append_array(host.step().events)
	return events


func _hp(actor: ActorRef) -> int:
	return host.actor_state(actor).hp()


func test_status_acts_from_the_next_tick_through_its_expiry_tick() -> void:
	var foe := _duel([_hex([_status(StatusDef.SLOW, 3000, 3)])])
	_submit(hero, foe, HEX)
	assert_eq(_walk(foe), 10.0, "tick T is not affected")
	assert_eq(host.actor_statuses(foe), {})
	assert_eq([_walk(foe), _walk(foe), _walk(foe)], [7.0, 7.0, 7.0], "T+1 .. T+3")
	assert_eq(_expires(foe, StatusDef.SLOW), 3)
	assert_eq(_walk(foe), 10.0)
	assert_eq(host.actor_statuses(foe), {})


func test_a_miss_applies_nothing() -> void:
	var shot := _hex([_status(StatusDef.SLOW, 3000, 60)])
	shot.delivery_kind = ActionDef.PROJECTILE
	shot.projectile_speed_units_s = 300.0
	shot.projectile_collision = ActionDef.FIXED_ENDPOINT
	shot.projectile_hit_radius = 8.0
	shot.projectile_expiry_ticks = 120
	var foe := _duel([shot])
	_submit(hero, foe, HEX)
	var events := host.step().events
	for i: int in 10:
		_walk(foe, events)
	assert_eq(events.filter(func(event: SimEvent) -> bool:
		return event.type == SimEvent.PROJECTILE_RELEASED).size(), 1, "the shot left")
	assert_eq(events.filter(func(event: SimEvent) -> bool:
		return event.type == SimEvent.ACTION_MISSED).size(), 1, "and missed")
	assert_eq(events.filter(func(event: SimEvent) -> bool:
		return event.type == SimEvent.ATTACK_HIT).size(), 0)
	assert_eq(_hp(foe), 1000)
	assert_eq(host.actor_statuses(foe), {})


func test_reapplying_keeps_the_larger_magnitude_and_later_expiry_in_both_orders() -> void:
	var weak := _hex([_status(StatusDef.SLOW, 1000, 100)], &"weak")
	var strong := _hex([_status(StatusDef.SLOW, 4000, 20)], &"strong")
	for order: Array in [[weak, strong], [strong, weak]]:
		var foe := _duel(order)
		_use(order[0].action_id, foe)
		_use(order[1].action_id, foe)
		host.step()
		var long_tick := 0 if order[0] == weak else 1
		assert_eq([_magnitude(foe, StatusDef.SLOW), _expires(foe, StatusDef.SLOW)], [4000, long_tick + 100])
		assert_eq(_walk(foe), 6.0, "nothing stacks")


func test_a_weaker_reapplication_on_the_last_active_tick_keeps_the_entry() -> void:
	var strong := _hex([_status(StatusDef.SLOW, 4000, 3)], &"strong")
	var weak := _hex([_status(StatusDef.SLOW, 1000, 3)], &"weak")
	var foe := _duel([strong, weak])
	_use(&"strong", foe)
	_run(2)
	_use(&"weak", foe)
	assert_eq(_magnitude(foe, StatusDef.SLOW), 4000)
	host.step()
	assert_eq([_magnitude(foe, StatusDef.SLOW), _expires(foe, StatusDef.SLOW)], [4000, 6])


func test_armor_break_is_a_percent_row_read_by_the_damage_function() -> void:
	var breaker := _hex([_status(StatusDef.ARMOR_BREAK, 2500, 5)])
	var foe := _duel([breaker], [], &"fixture", 40)
	assert_eq(_of(_use(HEX, foe), SimEvent.ATTACK_HIT)[0].applied_damage, 60, "DEF 40 on tick T")
	assert_eq(_of(_use(&"strike", foe), SimEvent.ATTACK_HIT)[0].applied_damage, 70, "DEF 30")
	assert_eq(host.actor_state(foe).combat_stats().physical_def, 30)
	assert_eq(host.actor_state(foe).final_stats().physical_def, 40, "the status-free block is untouched")
	_run(4)
	assert_eq(_of(_use(&"strike", foe), SimEvent.ATTACK_HIT)[0].applied_damage, 60)
	assert_eq(host.actor_state(foe).combat_stats().physical_def, 40)


func test_armor_break_sums_with_other_percent_rows_and_survives_a_stat_change() -> void:
	var rows: Array[TypedStatContribution] = [TypedStatContribution.create(
		&"armor", StatRegistry.PHYSICAL_DEF, StatRegistry.PERCENT_BPS, 5000)]
	_start_host()
	var list: Array[ActionDef] = [_hex([_status(StatusDef.ARMOR_BREAK, 2500, 100),
		_status(StatusDef.SLOW, 5000, 100)])]
	hero = _body(Combatant.Team.PLAYER, Vector2.ZERO, list)
	var foe := _body(Combatant.Team.ENEMY, Vector2(30, 0), [_claw()], 1000, &"fixture", 40, 0, 100, rows)
	_use(HEX, foe)
	host.step()
	assert_eq(host.actor_state(foe).combat_stats().physical_def, 50, "40 x (100% + 50% - 25%)")
	var replacement: Array[TypedStatContribution] = [TypedStatContribution.create(
		&"armor", StatRegistry.PHYSICAL_DEF, StatRegistry.FLAT, 40)]
	assert_eq(host.queue_stat_change_v101(foe, 1, replacement), &"")
	host.step()
	assert_eq(host.actor_state(foe).final_stats().physical_def, 80)
	assert_eq(host.actor_state(foe).combat_stats().physical_def, 60)
	assert_eq(_walk(foe), 5.0, "Slow also survives")


func test_haste_adds_flat_attack_speed_and_cast_speed_only_when_authored() -> void:
	for cast: bool in [false, true]:
		var attack := _claw()
		attack.action_id = &"swing"
		attack.cooldown_group = &"swing"
		attack.windup_ticks = 20
		var spell := attack.duplicate_def()
		spell.action_id = &"spell"
		spell.cooldown_group = &"spell"
		spell.speed_channel = StatRegistry.CAST_SPEED
		_start_host()
		var list: Array[ActionDef] = [_hex([StatusDef.create(StatusDef.HASTE, 5000, 200, cast)])]
		hero = _body(Combatant.Team.PLAYER, Vector2.ZERO, list)
		var foe := _body(Combatant.Team.ENEMY, Vector2(30, 0), [_claw(), attack, spell])
		_use(HEX, foe)
		host.step()
		var started: SimEvent = _of(_foe_uses(foe, &"swing"), SimEvent.ACTION_STARTED)[0]
		assert_eq(started.release_tick - started.start_tick, 14, "ceil(20 x 10000 / 15000)")
		_run(20)
		started = _of(_foe_uses(foe, &"spell"), SimEvent.ACTION_STARTED)[0]
		assert_eq(started.release_tick - started.start_tick, 14 if cast else 20)


func test_haste_stays_under_the_speed_cap() -> void:
	var rows: Array[TypedStatContribution] = [TypedStatContribution.create(
		&"gear", StatRegistry.ATTACK_SPEED, StatRegistry.FLAT, 9000)]
	_start_host()
	var list: Array[ActionDef] = [_hex([_status(StatusDef.HASTE, 5000, 60)])]
	hero = _body(Combatant.Team.PLAYER, Vector2.ZERO, list)
	var foe := _body(Combatant.Team.ENEMY, Vector2(30, 0), [_claw()], 1000, &"fixture", 0, 0, 100, rows)
	_use(HEX, foe)
	host.step()
	assert_eq(host.actor_state(foe).combat_stats().attack_speed, 20000)


func test_burn_pulses_on_exact_ticks_with_the_matk_of_the_start() -> void:
	_start_host()
	var list: Array[ActionDef] = [_action(&"strike"), _hex([_status(StatusDef.BURN, 1500, 90)])]
	hero = _body(Combatant.Team.PLAYER, Vector2.ZERO, list, 1000, &"fixture", 0, 0, 105)
	var foe := _body(Combatant.Team.ENEMY, Vector2(30, 0), [_claw()], 1000, &"fixture", 0, 5)
	_use(HEX, foe)
	assert_eq(_hp(foe), 900)
	var rows: Array[TypedStatContribution] = [TypedStatContribution.create(
		&"gear", StatRegistry.MAGIC_ATK, StatRegistry.FLAT, 900)]
	assert_eq(host.queue_stat_change_v101(hero, 1, rows), &"")
	var pulses: Array = []
	for event: SimEvent in _run(200):
		if event.type == SimEvent.ATTACK_HIT:
			pulses.append([event.tick, event.applied_damage])
			assert_eq([event.delivery_kind, event.actor.actor_id, event.other_actor.actor_id,
				event.origin_family_id, event.impact_index],
				[StatusDef.BURN, hero.actor_id, foe.actor_id, &"sword", -1])
	assert_eq(pulses, [[30, 10], [60, 10], [90, 10]], "floor(105 x 0.15) = 15, less 5 MDEF")
	assert_eq(_hp(foe), 870)
	assert_eq(host.actor_statuses(foe), {})


func test_lethal_burn_dies_once_and_is_attributed_without_hit_resource() -> void:
	for class_id: StringName in [&"warrior", &"wizard"]:
		var foe := _duel([_hex([_status(StatusDef.BURN, 5000, 120)])], [], &"fixture", 0, 140)
		var row := _row(class_id, {"regen_x100": 0, "initial_x100": 0})
		var ids: Array[StringName] = []
		assert_true(host.register_class_actions(hero, &"rank_1", ids, row.resource_id, row.capacity_x100,
			0, 0, row.regen_interval_ticks, _rule(row)))
		_use(HEX, foe)
		assert_eq(_amount(), 600 if class_id == &"warrior" else 0, "the applying hit itself")
		var events := _run(150)
		var deaths := events.filter(func(event: SimEvent) -> bool: return event.type == SimEvent.ACTOR_DIED)
		var kills := events.filter(func(event: SimEvent) -> bool: return event.killed)
		assert_eq([deaths.size(), kills.size()], [1, 1])
		assert_eq([deaths[0].actor.actor_id, deaths[0].tick], [foe.actor_id, 30])
		assert_eq([kills[0].actor.actor_id, kills[0].other_actor.actor_id, kills[0].origin_family_id,
			kills[0].applied_damage], [hero.actor_id, foe.actor_id, &"sword", 40])
		assert_eq(_amount(), 600 if class_id == &"warrior" else 1000, "a kill counts, a pulse is no hit")


func test_a_burn_pulse_on_the_hero_gives_no_hit_taken_resource_or_loss() -> void:
	for class_id: StringName in [&"warrior", &"archer"]:
		var foe := _duel([], [_status(StatusDef.BURN, 2000, 60)])
		var row := _row(class_id, {"regen_x100": 0, "initial_x100": 1000})
		var ids: Array[StringName] = []
		assert_true(host.register_class_actions(hero, &"rank_1", ids, row.resource_id, row.capacity_x100,
			1000, 0, row.regen_interval_ticks, _rule(row)))
		_foe_uses(foe, &"venom")
		var after_hit := _amount()
		assert_eq(after_hit, 1400 if class_id == &"warrior" else 500)
		_run(90)
		assert_eq(_hp(hero), 1000 - 100 - 40)
		assert_eq(_amount(), after_hit)


func _caster_actions() -> Array:
	var cast := _action(&"cast")
	cast.windup_ticks = 10
	cast.recovery_ticks = 5
	cast.cooldown_ticks = 100
	var skill := _action(SKILL, ActionDef.CLASS_ACTIVE)
	skill.resource_id = &"rage"
	skill.resource_cost = 3000
	skill.windup_ticks = 10
	skill.cooldown_ticks = 100
	return [cast, skill]


func test_stun_before_release_cancels_without_refund_and_blocks_until_it_ends() -> void:
	for id: StringName in [&"cast", SKILL]:
		var foe := _duel(_caster_actions(), [_status(StatusDef.STUN, 0, 20)])
		var ids: Array[StringName] = [SKILL]
		assert_true(host.register_class_actions(hero, &"rank_1", ids, &"rage", 10000, 10000, 0, 30))
		_use(id, foe)
		var ready := host._scheduler.cooldown_ready_tick(hero, id)
		_foe_uses(foe, &"venom")
		var stunned := host.step()
		assert_eq(_of(stunned, SimEvent.ACTION_CANCELLED).size(), 1, String(id))
		assert_eq(_amount(), 7000 if id == SKILL else 10000, "no refund")
		assert_eq(host._scheduler.cooldown_ready_tick(hero, id), ready)
		assert_eq(host.submit_attack(AttackIntent.create(900, hero, foe, &"strike")), ActionScheduler.STUNNED)
		_sequence = 1000
		assert_eq(_walk(hero), 0.0)
		assert_eq(_run(30).filter(func(event: SimEvent) -> bool:
			return event.type == SimEvent.ATTACK_HIT).size(), 0)
		assert_eq(_hp(foe), 1000)
		assert_eq(_walk(hero), 10.0)


func test_stun_lasts_exactly_its_ticks() -> void:
	var foe := _duel([], [_status(StatusDef.STUN, 0, 3)])
	_foe_uses(foe, &"venom")
	assert_eq([_walk(hero), _walk(hero), _walk(hero), _walk(hero)], [0.0, 0.0, 0.0, 10.0])


func test_a_request_accepted_before_the_stun_acts_is_rejected_at_start() -> void:
	var foe := _duel([], [_status(StatusDef.STUN, 0, 20)])
	_foe_uses(foe, &"venom")
	_submit(hero, foe, &"strike")  # accepted: the stun does not act until the next step
	var result := host.step()
	assert_true(_rejected(result, ActionScheduler.STUNNED))
	assert_eq(_of(result, SimEvent.ACTION_STARTED).size(), 0)
	assert_eq(_of(result, SimEvent.ATTACK_HIT).size(), 0)
	assert_eq(_hp(foe), 1000)


func test_the_equipped_weapon_active_is_not_ready_while_stunned() -> void:
	var diag := ValidationResult.new()
	var primary := EffectivePrimarySnapshot.from_allocation(AttributeAllocation.new(), &"sword",
		&"sword", [], diag)
	assert_true(diag.is_valid(), diag.summary())
	_start_host()
	var list: Array[ActionDef] = [_action(&"strike"), _action(&"cleave", ActionDef.WEAPON_ACTIVE)]
	hero = _body(Combatant.Team.PLAYER, Vector2.ZERO, list, 1000, &"fixture", 0, 0, 100, [], primary)
	var venom := _claw([_status(StatusDef.STUN, 0, 20)])
	venom.action_id = &"venom"
	venom.cooldown_group = &"venom"
	var foe := _body(Combatant.Team.ENEMY, Vector2(30, 0), [_claw(), venom])
	assert_true(host.acquire_target(hero, TargetPolicy.any()).equals(foe))
	assert_true(host.equipped_weapon_active_status(hero).ready)
	_foe_uses(foe, &"venom")
	host.step()
	var status := host.equipped_weapon_active_status(hero)
	assert_eq([status.remaining_ticks, status.ready], [0, false], "only the stun holds it")
	_run(20)
	assert_true(host.equipped_weapon_active_status(hero).ready)


func test_stun_after_release_does_not_recall_the_released_effect() -> void:
	var shot := _action(&"shot", ActionDef.NORMAL, ActionDef.PROJECTILE)
	shot.recovery_ticks = 20
	var foe := _duel([shot], [_status(StatusDef.STUN, 0, 30)])
	_use(&"shot", foe)
	_foe_uses(foe, &"venom")
	var events := _run(20)
	assert_eq(events.filter(func(event: SimEvent) -> bool: return event.type == SimEvent.ACTION_CANCELLED).size(), 0)
	assert_eq(_hp(foe), 900)


func test_stun_drops_the_impacts_still_owed() -> void:
	var flurry := _action(&"flurry")
	flurry.impact_offsets = [0, 10, 20]
	flurry.recovery_ticks = 21
	var foe := _duel([flurry], [_status(StatusDef.STUN, 0, 30)])
	_use(&"flurry", foe)
	_foe_uses(foe, &"venom")
	_run(30)
	assert_eq(_hp(foe), 900)


func test_boss_ignores_stun_and_takes_half_slow_rounded_down() -> void:
	var hex := _hex([_status(StatusDef.STUN, 0, 30), _status(StatusDef.SLOW, 3001, 60)])
	var boss := _duel([hex], [], &"hollow_warden")
	_use(HEX, boss)
	host.step()
	assert_eq(host.actor_statuses(boss).keys(), [StatusDef.SLOW])
	assert_eq(_magnitude(boss, StatusDef.SLOW), 1500)
	assert_eq(_walk(boss), 8.5)
	boss = _duel([_hex([_status(StatusDef.SLOW, 1, 60)])], [], &"mire_matron")
	_use(HEX, boss)
	host.step()
	assert_eq(host.actor_statuses(boss), {}, "half of 1 bps is nothing")


func test_statuses_end_with_the_actor_and_the_attempt() -> void:
	var list := [_status(StatusDef.SLOW, 3000, 500), _status(StatusDef.BURN, 100, 500)]
	var foe := _duel([_hex(list)], [], &"fixture", 0, 100)
	var died := _use(HEX, foe)
	assert_eq(_of(died, SimEvent.ACTOR_DIED).size(), 1)
	assert_eq([host._statuses.size(), host._landed_statuses.size()], [0, 0], "a dead victim gets nothing")
	foe = _duel([_hex(list)])
	_use(HEX, foe)
	assert_true(host.remove_actor(foe))
	assert_eq(host._landed_statuses.size(), 0)
	foe = _duel([_hex(list)])
	_use(HEX, foe)
	host.step()
	assert_true(host.remove_actor(foe))
	assert_eq([host._statuses.size(), _run(60).size()], [0, 0])
	foe = _duel([_hex(list)])
	_use(HEX, foe)
	host.step()
	var old := foe
	assert_true(host.start(2, ValidationResult.new(), 8, &"char_1", true))
	assert_eq([host._statuses.size(), host._landed_statuses.size()], [0, 0])
	hero = _body(Combatant.Team.PLAYER, Vector2.ZERO, [_action(&"strike")])
	foe = _body(Combatant.Team.ENEMY, Vector2(30, 0), [_claw()])
	assert_eq(foe.actor_id, old.actor_id, "the id is reused by the next generation")
	assert_eq(host.actor_statuses(foe), {})
	assert_eq(host.actor_statuses(old), {})
	assert_eq(_walk(foe), 10.0)


func test_ground_zone_pulses_apply_their_own_list() -> void:
	var field := _area(&"field", false)
	field.statuses = [_status(StatusDef.SLOW, 1000, 5)]
	field.area_zone_duration_ticks = 20
	field.area_zone_pulse_interval_ticks = 10
	field.area_zone_statuses = [_status(StatusDef.SLOW, 4000, 5)]
	var foe := _duel([field])
	_submit(hero, foe, &"field")
	var seen: Array = []
	for i: int in 58:
		host.step()
		seen.append(_magnitude(foe, StatusDef.SLOW))
	# Primary at tick 30, pulses at 40 and 50; each lasts five ticks from the next one.
	var expected: Array = []
	for tick: int in 58:
		expected.append(1000 if tick in range(31, 36) else (4000 if tick in range(41, 46) or tick in range(51, 56) else -1))
	assert_eq(seen, expected)


## R02: two differently authored data rows run through the same code.
func test_data_only_variants_need_no_code() -> void:
	var results: Array = []
	for variant: Array in [[StatusDef.BURN, 1500, 60], [StatusDef.BURN, 8000, 90]]:
		var foe := _duel([_hex([_status(variant[0], variant[1], variant[2])])])
		_use(HEX, foe)
		_run(100)
		results.append(_hp(foe))
	assert_eq(results, [900 - 2 * 15, 900 - 3 * 80])


func test_without_statuses_nothing_is_tracked() -> void:
	var foe := _duel([])
	_use(&"strike", foe)
	_run(3)
	assert_eq([host._statuses.size(), host._landed_statuses.size()], [0, 0])
	assert_true(host.actor_state(foe).combat_stats().equals(host.actor_state(foe).final_stats()))


func test_traces_are_identical_at_every_playback_speed() -> void:
	var baseline := _trace(1, 60)
	assert_gt(baseline.size(), 0)
	for scale: int in [1, 2, 3, 4]:
		for fps: int in [30, 60, 120]:
			assert_eq(_trace(scale, fps), baseline, "%dx at %d fps" % [scale, fps])


## Per fixed step: hit events, the foe's position and its statuses.
func _trace(scale: int, fps: int) -> Array:
	var foe := _duel([_hex([_status(StatusDef.SLOW, 3000, 45), _status(StatusDef.BURN, 2000, 90),
		_status(StatusDef.STUN, 0, 12), _status(StatusDef.ARMOR_BREAK, 5000, 40)])], [], &"fixture", 20)
	_submit(hero, foe, HEX)
	var clock := FixedStepAccumulator.new()
	assert_true(clock.set_time_scale(scale, true))
	var trace: Array = []
	var steps := 0
	while steps < 120:
		for i: int in clock.advance(1.0 / float(fps)):
			if steps >= 120:
				break
			_sequence += 1
			host.submit_move(MoveIntent.toward_point(_sequence, foe, Vector2(30, 5000), 0.0))
			var hits := _of(host.step(), SimEvent.ATTACK_HIT).map(func(event: SimEvent) -> Array:
				return [event.tick, event.applied_damage, event.delivery_kind])
			trace.append([hits, host.actor_snapshot(foe).actor.position, host.actor_statuses(foe).duplicate(true)])
			steps += 1
	return trace
