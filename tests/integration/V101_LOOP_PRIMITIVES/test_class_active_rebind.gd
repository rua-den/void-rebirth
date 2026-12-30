extends GutTest
## V101-D64 rule 2: class actives stay bound through a weapon swap on the real typed host.
## Weapon lanes, the class action and every actor are synthetic.

const BASH: StringName = &"bash"

var host: SimulationHost
var hero: ActorRef
var foe: ActorRef
var _sequence: int = 0
var _result: Dictionary = {}


func after_each() -> void:
	if host != null:
		host.stop()
	host = null


func _action(id: StringName, category: StringName, family: StringName, group: StringName = id) -> ActionDef:
	var def := ActionDef.new()
	def.action_id = id
	def.cooldown_group = group
	def.category = category
	def.origin_family_id = family
	def.range_units = 200.0
	def.recovery_ticks = 1
	return def


func _bash(family: StringName = &"sword", coefficient: int = 10000, windup: int = 0) -> ActionDef:
	var def := _action(BASH, ActionDef.CLASS_ACTIVE, family)
	def.resource_id = &"rage"
	def.resource_cost = 3000
	def.coefficient_bps = coefficient
	def.windup_ticks = windup
	def.cooldown_ticks = 300
	return def


func _lanes(family: StringName) -> Array[ActionDef]:
	return [_action(StringName(String(family) + "_normal"), ActionDef.NORMAL, family, &"basic"),
		_action(StringName(String(family) + "_active"), ActionDef.WEAPON_ACTIVE, family, &"weapon_active")]


func _spawn(team: Combatant.Team, position: Vector2, actions: Array[ActionDef]) -> ActorRef:
	var base := StatBlock.create(1000, 100, 0)
	base.attack_speed = 10000
	base.cast_speed = 10000
	base.projectile_speed = 10000
	var spawn := ActorSpawn.new()
	spawn.profile = ClassStatProfile.create(&"fixture", &"w3", base, StatBlock.new())
	spawn.definition_id = &"fixture"
	spawn.team = team
	spawn.position = position
	spawn.action_definitions = actions
	spawn.normal_action_id = actions[0].action_id
	var diag := ValidationResult.new()
	var actor := host.register_actor(spawn, diag)
	assert_true(diag.is_valid(), diag.summary())
	return actor


func _open(skill: ActionDef = _bash(), more: Array[ActionDef] = []) -> void:
	host = SimulationHost.new()
	assert_true(host.start(1, ValidationResult.new(), 7, &"char_1", true))
	var actions := _lanes(&"sword")
	actions.append(skill)
	actions.append_array(more)
	hero = _spawn(Combatant.Team.PLAYER, Vector2.ZERO, actions)
	var claw := _action(&"claw", ActionDef.NORMAL, &"claw")
	foe = _spawn(Combatant.Team.ENEMY, Vector2(30, 0), [claw])
	var ids: Array[StringName] = [BASH]
	for extra: ActionDef in more:
		ids.append(extra.action_id)
	assert_true(host.register_class_actions(hero, &"rank_1", ids, &"rage", 10000, 10000, 0, 30))


## Runs one step whose phase 0 swaps to `actions`; true when the host prepared and committed it.
func _swap(actions: Array[ActionDef]) -> bool:
	_result = {"done": false}
	assert_eq(host.queue_boundary_action(hero, 1, func() -> Variant:
		var token := host.prepare_weapon_rebind(hero, actions, actions[0].action_id)
		if token != null:
			_result.done = host.commit_weapon_rebind(hero, token)
		return null), &"")
	host.step()
	return _result.done


func _use(id: StringName) -> void:
	_sequence += 1
	assert_eq(host.submit_attack(AttackIntent.create(_sequence, hero, foe, id)), &"")


func _bound() -> ActionDef:
	return host._bound_actions[hero.actor_id].get(BASH)


func test_two_lane_swap_keeps_the_class_action_its_cooldown_and_slot() -> void:
	_open()
	_use(BASH)
	host.step()
	var ready := host._scheduler.cooldown_ready_tick(hero, BASH)
	host.step()
	assert_true(_swap(_lanes(&"saber")), "the two-action call stays valid")
	assert_eq(_bound().origin_family_id, &"saber")
	assert_eq(_bound().coefficient_bps, 10000)
	assert_eq(host._scheduler.cooldown_ready_tick(hero, BASH), ready)
	assert_eq(host.class_resource_amount(hero), 7000)
	for i: int in 300:
		host.step()
	_use(BASH)
	var event: SimEvent = host.step().events[0]
	assert_eq([event.type, event.action_def_id, event.origin_family_id], [SimEvent.ACTION_STARTED, BASH, &"saber"])
	assert_eq(host.class_resource_amount(hero), 4000)


func test_a_recompiled_class_action_replaces_the_data() -> void:
	_open()
	var actions := _lanes(&"saber")
	actions.append(_bash(&"saber", 11500))
	assert_true(_swap(actions))
	assert_eq([_bound().origin_family_id, _bound().coefficient_bps], [&"saber", 11500])


func test_a_queued_class_request_survives_and_starts_with_the_new_definition(
		full_health: bool = use_parameters([true, false])) -> void:
	_open()
	if not full_health:
		var wound := DamageRequest.create_v101(hero, foe, StatBlock.create(1, 1, 0),
			DamageRequest.PHYSICAL, StatRegistry.BPS)
		assert_eq(host.actor_state(foe).apply_damage(wound).applied, 1)
	var actions := _lanes(&"saber")
	actions.append(_bash(&"saber", 11500))
	_use(BASH)
	assert_true(_swap(actions))  # phase 0 of the step that starts the request
	assert_eq(host.class_resource_amount(hero), 7000)
	# The queued Bash snapshots Saber at start. Full HP gives floor(110 × 1.15).
	assert_eq(_bound().coefficient_bps, 11500)
	assert_eq(host.actor_state(foe).hp(), 1000 - 126 if full_health else 999 - 115)


func test_a_swap_cannot_add_retag_or_regroup_a_class_action() -> void:
	_open()
	var other := _bash(&"saber")
	other.action_id = &"other"
	other.cooldown_group = &"other"
	var regrouped := _bash(&"saber")
	regrouped.cooldown_group = &"fresh"
	var retagged := _action(BASH, ActionDef.WEAPON_ACTIVE, &"saber")
	for extra: ActionDef in [other, regrouped, retagged]:
		var actions := _lanes(&"saber")
		actions.append(extra)
		assert_false(_swap(actions), String(extra.action_id))
	assert_eq(_bound().origin_family_id, &"sword")


func test_the_lanes_are_still_exactly_one_normal_and_one_weapon_active() -> void:
	_open()
	var only_normal: Array[ActionDef] = [_lanes(&"saber")[0]]
	assert_false(_swap(only_normal))
	var three := _lanes(&"saber")
	three.append(_action(&"second", ActionDef.WEAPON_ACTIVE, &"saber"))
	assert_false(_swap(three))


func test_a_class_action_compiled_for_another_family_is_refused() -> void:
	_open()
	for stale: StringName in [&"sword", &""]:
		var actions := _lanes(&"saber")
		actions.append(_bash(stale, 11500))
		assert_false(_swap(actions), "'%s'" % stale)
	assert_eq([_bound().origin_family_id, _bound().coefficient_bps], [&"sword", 10000])
	assert_true(_swap(_lanes(&"saber")), "the two-action call stays valid")
	assert_eq(_bound().origin_family_id, &"saber")


func test_two_class_actives_stay_bound_and_a_running_one_delays_the_swap() -> void:
	var kick := _bash(&"sword", 5000)
	kick.action_id = &"kick"
	kick.cooldown_group = &"kick"
	var more: Array[ActionDef] = [kick]
	_open(_bash(&"sword", 10000, 10), more)
	_use(BASH)
	host.step()
	assert_false(_swap(_lanes(&"saber")), "the class action has not finished")
	assert_eq(_bound().origin_family_id, &"sword")
	for i: int in 12:
		host.step()
	assert_eq(host.actor_state(foe).hp(), 900, "the running action landed with its own data")
	assert_true(_swap(_lanes(&"saber")))
	var bound: Dictionary = host._bound_actions[hero.actor_id]
	assert_eq([bound[BASH].origin_family_id, bound[&"kick"].origin_family_id], [&"saber", &"saber"])
	_use(&"kick")
	var event: SimEvent = host.step().events[0]
	assert_eq([event.action_def_id, event.origin_family_id], [&"kick", &"saber"])
