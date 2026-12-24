extends "res://tests/unit/V101_LOOP_RESOURCE/resource_case.gd"
## V101-D62: the `self` delivery kind through the real typed host. Synthetic War Cry data.

const CRY: StringName = &"cry"
const RAGE: int = 10000


func _cry(haste: int = 1200) -> ActionDef:
	var def := _action(CRY, ActionDef.CLASS_ACTIVE, ActionDef.SELF)
	def.coefficient_bps = 0
	def.range_units = 0.0
	def.resource_id = &"rage"
	def.resource_cost = 3000
	def.windup_ticks = 4
	def.recovery_ticks = 12
	def.cooldown_ticks = 900
	def.statuses = [StatusDef.create(StatusDef.HASTE, haste, 480)]
	return def


## A hero holding `def` with a full pool and one foe in front.
func _open_cry(def: ActionDef = _cry()) -> ActorRef:
	_start_host()
	var actions: Array[ActionDef] = [_action(&"strike"), def]
	hero = _spawn(Combatant.Team.PLAYER, Vector2.ZERO, 1000, actions)
	var foe := _foe(Vector2(30, 0))
	var ids: Array[StringName] = [def.action_id]
	assert_true(host.register_class_actions(hero, &"rank_1", ids, &"rage", RAGE, RAGE, 0, 30))
	return foe


func _speed() -> int:
	return host.actor_state(hero).combat_stats().attack_speed


func _run(ticks: int) -> Array[SimEvent]:
	var events: Array[SimEvent] = []
	for i: int in ticks:
		events.append_array(host.step().events)
	return events


func test_haste_applies_at_the_release_tick_and_acts_from_the_next() -> void:
	var foe := _open_cry()
	var events: Array[SimEvent] = []
	_submit(hero, hero, CRY)
	events.append_array(_run(5))  # ticks 0..4, release on 4
	assert_eq(host.actor_statuses(hero), {})
	assert_eq(_speed(), 10000)
	events.append_array(_run(1))  # tick 5
	assert_eq(host.actor_statuses(hero)[StatusDef.HASTE], {"magnitude_bps": 1200, "expires_tick": 484})
	assert_eq(_speed(), 11200)
	events.append_array(_run(500))
	assert_eq(_speed(), 10000, "expired")
	assert_eq(events.map(func(event: SimEvent) -> StringName: return event.type),
		[SimEvent.ACTION_STARTED], "no hit and no miss")
	assert_eq(events[0].delivery_kind, ActionDef.SELF)
	assert_eq([events[0].actor.actor_id, events[0].other_actor.actor_id], [hero.actor_id, hero.actor_id])
	assert_eq([host.actor_state(hero).hp(), host.actor_state(foe).hp()], [1000, 1000])
	assert_eq(_amount(), RAGE - 3000, "one debit, no gain")


func test_a_self_cast_keeps_facing_and_generates_no_resource() -> void:
	_start_host()
	var actions: Array[ActionDef] = [_action(&"strike"), _cry()]
	hero = _spawn(Combatant.Team.PLAYER, Vector2.ZERO, 1000, actions)
	var foe := _foe(Vector2(-30, 0))
	var ids: Array[StringName] = [CRY]
	var row := _row(&"warrior", {"regen_x100": 0, "initial_x100": RAGE})
	assert_true(host.register_class_actions(hero, &"rank_1", ids, &"rage", RAGE, RAGE, 0, 30, _rule(row)))
	_use(&"strike", foe)
	var facing := host.actor_facing(hero)
	_submit(hero, hero, CRY)
	_run(20)
	assert_eq(host.actor_facing(hero), facing)
	assert_eq(_amount(), RAGE - 3000, "the earlier hit was already at capacity")


func test_cooldown_blocks_a_second_cast_without_a_second_debit() -> void:
	_open_cry()
	_submit(hero, hero, CRY)
	_run(20)
	_submit(hero, hero, CRY)
	var result := host.step()
	assert_true(_rejected(result, IntentRejection.ON_COOLDOWN))
	assert_eq(_amount(), RAGE - 3000)


func test_stun_before_release_cancels_the_self_cast_without_refund() -> void:
	var foe := _open_cry()
	var venom := _action(&"venom")
	venom.origin_family_id = &"claw"
	venom.statuses = [StatusDef.create(StatusDef.STUN, 0, 20)]
	host._bound_actions[foe.actor_id][&"venom"] = venom
	_submit(hero, hero, CRY)
	host.step()
	_submit(foe, hero, &"venom")
	_run(30)
	assert_false(host.actor_statuses(hero).has(StatusDef.HASTE))
	assert_eq(_amount(), RAGE - 3000)


func test_self_definitions_are_refused_outside_the_self_cast_contract() -> void:
	assert_true(_cry().validate().is_valid())
	var broken: Array[ActionDef] = []
	for i: int in 9:
		broken.append(_cry())
	broken[0].category = ActionDef.WEAPON_ACTIVE
	broken[0].origin_family_id = &"sword"
	broken[0].resource_id = &""
	broken[0].resource_cost = 0
	broken[1].coefficient_bps = 10000
	broken[2].statuses = []
	broken[3].statuses = [StatusDef.create(StatusDef.SLOW, 1000, 10)]
	broken[4].area_shape = ImpactShape.circle(Vector2.ZERO, 10.0)
	broken[4].area_max_targets = 1
	broken[5].projectile_speed_units_s = 100.0
	broken[6].impact_offsets = [4, 8]
	broken[7].supplemental_attribute_id = &"str"
	broken[7].supplemental_coefficient_bps = 100
	broken[8].statuses.append(StatusDef.create(StatusDef.STUN, 0, 10))
	for i: int in broken.size():
		assert_false(broken[i].validate().is_valid(), "case %d" % i)


func test_other_delivery_kinds_still_refuse_the_caster_and_a_zero_coefficient() -> void:
	var foe := _open_cry()
	var intent := AttackIntent.create(50, hero, hero, &"strike")
	assert_eq(host.submit_attack(intent), IntentRejection.INVALID_PAYLOAD)
	assert_eq(host.submit_attack(AttackIntent.create(51, hero, foe, CRY)), IntentRejection.INVALID_PAYLOAD,
		"a self-cast takes no other target")
	for delivery: StringName in [ActionDef.MELEE, ActionDef.PROJECTILE, ActionDef.INSTANT]:
		var def := _action(&"zero", ActionDef.NORMAL, delivery)
		def.coefficient_bps = 0
		assert_false(def.validate().is_valid(), String(delivery))
