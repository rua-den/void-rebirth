extends "res://tests/unit/V101_LOOP_WARRIOR/warrior_case.gd"

const SCATTER := &"archer_scatter_bolts"
const VOLLEY := &"archer_volley"


func test_each_rank_has_one_instant_contact_with_branch_synergy() -> void:
	var plain: Array[int] = [8000, 8800, 9600, 10400, 11200]
	var synergy: Array[int] = [9200, 10120, 11040, 11960, 12880]
	for family: StringName in [&"slingshot", &"bow", &"crossbow"]:
		for rank: int in range(1, 6):
			var action := ClassSkillCompiler.compile(&"archer", SCATTER, rank, family).action
			assert_eq([action.delivery_kind, action.coefficient_bps, action.windup_ticks,
				action.recovery_ticks, Array(action.impact_offsets)],
				[ActionDef.INSTANT, synergy[rank - 1] if family == &"crossbow" else plain[rank - 1],
					16, 24, []])
			assert_eq([action.area_shape.kind, action.range_units, action.area_max_targets,
				action.resource_id, action.resource_cost, action.cooldown_ticks],
				[ImpactShape.Kind.CONE, 220.0, 7, &"focus", 4500, 720])
			assert_almost_eq(action.area_shape.half_angle_radians, PI / 6.0, 0.0001)
	assert_eq(ClassSkillCompiler.compile(&"archer", SCATTER, 1, &"wand").reason,
		ClassSkillCompiler.WRONG_FAMILY)


func test_manual_cone_hits_seven_distinct_victims_once() -> void:
	var inside: Array[Vector2] = []
	for offset: int in 8:
		inside.append(Vector2(140 + 10 * offset, 0))
	var positions := inside + [Vector2(221, 0), Vector2(100, 70)]
	var targets := _arena(positions, [SCATTER], 4500)
	assert_eq(host.submit_attack(AttackIntent.create(1, hero, targets[0], SCATTER)), &"")
	var hits: Dictionary = {}
	for tick: int in 41:
		for event: SimEvent in host.step().events:
			if event.action_def_id == SCATTER and event.type == SimEvent.ATTACK_HIT:
				var target_id := event.other_actor.actor_id
				assert_false(hits.has(target_id))
				assert_eq(event.tick, 16)
				hits[target_id] = true
	assert_eq(hits.size(), 7)
	for index: int in targets.size():
		assert_eq(hits.has(targets[index].actor_id), index < 7)
	assert_eq(host.class_resource_amount(hero), 0)


func test_an_unaffordable_manual_cast_preserves_focus_and_cooldown() -> void:
	var targets := _arena([Vector2(120, 0)], [SCATTER], 4499)
	assert_eq(host.submit_attack(AttackIntent.create(1, hero, targets[0], SCATTER)), &"")
	assert_true(host.step().rejections.any(func(rejection: IntentRejection) -> bool:
		return rejection.diagnostics.has_code(ClassActionState.INSUFFICIENT_RESOURCE)))
	assert_eq(host.class_resource_amount(hero), 4499)
	assert_eq(host.class_action_status(hero)[0]["cooldown_remaining"], 0)

func test_idle_skips_scatter_below_cost_and_uses_slots_in_order() -> void:
	for attempt: Array in [
		[4499, [SCATTER, VOLLEY], VOLLEY, 2699],
		[4500, [SCATTER, VOLLEY], SCATTER, 0],
		[4500, [VOLLEY, SCATTER], VOLLEY, 2700],
	]:
		var targets := _arena([Vector2(120, 0)], attempt[1], attempt[0])
		assert_true(host.set_weapon_active_autocast(hero, func() -> bool: return true))
		host.acquire_target(hero, TargetPolicy.any())
		var starts := host.step().events.filter(func(event: SimEvent) -> bool:
			return event.type == SimEvent.ACTION_STARTED and event.actor.equals(hero))
		assert_eq(starts.map(func(event: SimEvent) -> StringName: return event.action_def_id),
			[attempt[2]])
		assert_eq(host.class_resource_amount(hero), attempt[3])
		assert_eq(targets.size(), 1)


func _arena(positions: Array, slots: Array, focus: int) -> Array[ActorRef]:
	after_each()
	host = SimulationHost.new()
	assert_true(host.start(1, ValidationResult.new(), 7, &"char_1", true))
	var caster := _profile(100)
	var actions: Array[ActionDef] = [_normal(&"shot", &"slingshot")]
	var ids: Array[StringName] = []
	for id: StringName in slots:
		actions.append(ClassSkillCompiler.compile(&"archer", id, 1, &"slingshot").action)
		ids.append(id)
	hero = _spawn(Combatant.Team.PLAYER, Vector2.ZERO, caster, 1, actions)
	var targets: Array[ActorRef] = []
	for position: Vector2 in positions:
		targets.append(_spawn(Combatant.Team.ENEMY, position, _profile(1), 1,
			[_normal(&"claw", &"claw")]))
	assert_true(host.register_class_actions(hero, &"rank_1", ids, &"focus", 10000, focus, 0, 30))
	return targets


func _profile(attack: int) -> ClassStatProfile:
	var base := StatBlock.create(5000, attack, 0)
	base.attack_speed = StatRegistry.BPS
	base.cast_speed = StatRegistry.BPS
	base.projectile_speed = StatRegistry.BPS
	return ClassStatProfile.create(&"fixture", &"w10", base, StatBlock.new())
