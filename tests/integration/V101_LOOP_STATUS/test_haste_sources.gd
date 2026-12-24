extends "res://tests/unit/V101_LOOP_RESOURCE/resource_case.gd"
## V101-D72 through the real typed host: one Haste entry per source action, the auto-cast skip,
## the speed cap and no leftover entry across removal or a new attempt. Synthetic data.

const RAMPAGE: StringName = &"fixture_rampage"
const CRY: StringName = &"fixture_cry"
const RAGE: int = 10000


func _self_cast(id: StringName, magnitude: int, duration: int, cooldown: int = 0) -> ActionDef:
	var def := _action(id, ActionDef.CLASS_ACTIVE, ActionDef.SELF)
	def.coefficient_bps = 0
	def.range_units = 0.0
	def.resource_id = &"rage"
	def.resource_cost = 3000
	def.windup_ticks = 4
	def.recovery_ticks = 4
	def.cooldown_ticks = cooldown
	def.statuses = [StatusDef.create(StatusDef.HASTE, magnitude, duration)]
	return def


func _open_slots(skills: Array[ActionDef], attack_speed: int = 10000) -> ActorRef:
	_start_host()
	var actions: Array[ActionDef] = [_action(&"strike")]
	actions.append_array(skills)
	hero = _spawn(Combatant.Team.PLAYER, Vector2.ZERO, 1000, actions)
	if attack_speed != 10000:
		host.actor_state(hero).set_status_rows([] as Array[TypedStatContribution])
		assert_eq(host.queue_stat_change_v101(hero, 1, [TypedStatContribution.create(&"gear",
			StatRegistry.ATTACK_SPEED, StatRegistry.FLAT, attack_speed - 10000)]), &"")
	var foe := _foe(Vector2(30, 0))
	host.acquire_target(hero, TargetPolicy.any())
	var ids: Array[StringName] = []
	for skill: ActionDef in skills:
		ids.append(skill.action_id)
	assert_true(host.register_class_actions(hero, &"rank_1", ids, &"rage", RAGE, RAGE, 0, 30))
	return foe


func _speed() -> int:
	return host.actor_state(hero).combat_stats().attack_speed


func _haste() -> int:
	var statuses := host.actor_statuses(hero)
	return statuses[StatusDef.HASTE]["magnitude_bps"] if statuses.has(StatusDef.HASTE) else 0


## The action ids of the hero's starts over `ticks`.
func _starts(ticks: int) -> Array:
	var out: Array = []
	for i: int in ticks:
		for event: SimEvent in host.step().events:
			if event.type == SimEvent.ACTION_STARTED and event.actor.equals(hero):
				out.append([event.tick, event.action_def_id])
	return out


func test_two_self_casts_keep_their_own_expiry_and_never_add() -> void:
	_open_slots([_self_cast(RAMPAGE, 2500, 40), _self_cast(CRY, 2300, 60)])
	_submit(hero, hero, RAMPAGE)
	_idle(10)
	assert_eq([_haste(), _speed()], [2500, 12500])
	_submit(hero, hero, CRY)
	var seen: Array = []
	for i: int in 80:
		host.step()
		if seen.is_empty() or seen[-1] != [_haste(), _speed()]:
			seen.append([_haste(), _speed()])
	assert_eq(seen, [[2500, 12500], [2300, 12300], [0, 10000]])


## Auto-cast leaves a self-cast alone while a Haste at least as strong is active: no debit.
func test_auto_cast_skips_a_covered_self_cast() -> void:
	for row: Array in [[2300, [[0, RAMPAGE], [101, CRY]]], [2500, [[0, RAMPAGE], [101, CRY]]],
			[2600, [[0, RAMPAGE], [8, CRY]]]]:
		_open_slots([_self_cast(RAMPAGE, 2500, 96, 1000), _self_cast(CRY, row[0], 500, 1000)])
		assert_true(host.set_weapon_active_autocast(hero, func() -> bool: return true))
		var starts := _starts(130)
		assert_eq(starts.map(func(start: Array) -> StringName: return start[1]), [RAMPAGE, CRY], str(row[0]))
		if row[0] > 2500:
			assert_lt(starts[1][0], 20, "the stronger one follows at once")
		else:
			assert_gt(starts[1][0], 96, "only after the Haste ends")
		assert_eq(_amount(), RAGE - 6000)


func test_the_status_row_of_a_covered_self_cast_is_not_ready() -> void:
	_open_slots([_self_cast(RAMPAGE, 2500, 200), _self_cast(CRY, 2300, 200)])
	assert_eq(host.class_action_status(hero).map(func(row: Dictionary) -> bool: return row["ready"]),
		[true, true])
	_submit(hero, hero, RAMPAGE)
	_idle(10)
	assert_eq(host.class_action_status(hero).map(func(row: Dictionary) -> bool: return row["ready"]),
		[false, false], "its own and the weaker one")
	_submit(hero, hero, CRY)
	_idle(1)
	assert_eq(host.class_action_status(hero)[1]["ready"], false)


func test_the_speed_cap_still_holds() -> void:
	_open_slots([_self_cast(RAMPAGE, 5000, 30)], 17000)
	_idle(1)
	assert_eq(_speed(), 17000)
	_submit(hero, hero, RAMPAGE)
	_idle(10)
	assert_eq(_speed(), StatRegistry.MAX_SPEED_BPS)
	assert_eq(StatRegistry.MAX_SPEED_BPS, 20000)
	_idle(40)
	assert_eq(_speed(), 17000)


func test_repeats_do_not_stack() -> void:
	_open_slots([_self_cast(RAMPAGE, 2500, 100)])
	for i: int in 3:
		_submit(hero, hero, RAMPAGE)
		_idle(10)
		assert_eq(_speed(), 12500)


## A removed or dead hero and a new attempt start with no Haste.
func test_no_haste_survives_removal_or_a_new_attempt() -> void:
	_open_slots([_self_cast(RAMPAGE, 2500, 1000)])
	_submit(hero, hero, RAMPAGE)
	_idle(10)
	assert_true(host.remove_actor(hero))
	assert_true(host._statuses.is_empty())
	assert_true(host._landed_statuses.is_empty())
	_open_slots([_self_cast(RAMPAGE, 2500, 1000)])
	_submit(hero, hero, RAMPAGE)
	_idle(10)
	host.actor_state(hero)._hp = 0
	_idle(1)
	assert_true(host._statuses.is_empty())
	host.stop()
	assert_true(host.start(2, ValidationResult.new(), 8, &"char_1", true))
	assert_true(host._statuses.is_empty())
