extends "res://tests/unit/V101_LOOP_RESOURCE/resource_case.gd"
## V101-D55: a Stun that lands between two impacts drops every owed one, with no refund.

const WHIRL: StringName = &"whirl"


func _whirl() -> ActionDef:
	var def := _action(WHIRL, ActionDef.CLASS_ACTIVE, ActionDef.INSTANT)
	def.resource_id = &"rage"
	def.resource_cost = 4000
	def.windup_ticks = 10
	def.impact_offsets = [10, 20, 30]
	def.recovery_ticks = 32
	def.cooldown_ticks = 600
	def.area_shape = ImpactShape.circle(Vector2.ZERO, 90.0)
	def.area_center_source = true
	def.area_max_targets = 8
	return def


func test_stun_after_the_first_impact_lands_exactly_one() -> void:
	_start_host()
	var actions: Array[ActionDef] = [_action(&"strike"), _whirl()]
	hero = _spawn(Combatant.Team.PLAYER, Vector2.ZERO, 1000, actions)
	var claw := _action(&"claw")
	claw.origin_family_id = &"claw"
	var venom := _action(&"venom")
	venom.origin_family_id = &"claw"
	venom.statuses = [StatusDef.create(StatusDef.STUN, 0, 30)]
	var foe_actions: Array[ActionDef] = [claw, venom]
	var foe := _spawn(Combatant.Team.ENEMY, Vector2(30, 0), 1000, foe_actions)
	var ids: Array[StringName] = [WHIRL]
	assert_true(host.register_class_actions(hero, &"rank_1", ids, &"rage", 10000, 10000, 0, 30))
	var landed: Array[int] = []
	_submit(hero, foe, WHIRL)
	for tick: int in 70:
		if tick == 12:
			_submit(foe, hero, &"venom")
		for event: SimEvent in host.step().events:
			if event.type == SimEvent.ATTACK_HIT and event.actor.actor_id == hero.actor_id:
				landed.append(event.tick)
	assert_eq(landed, [10])
	assert_eq(_amount(), 6000, "debited once, no refund")
	assert_eq(host._scheduler.cooldown_ready_tick(hero, WHIRL), 600)
