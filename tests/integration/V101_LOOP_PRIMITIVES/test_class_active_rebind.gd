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


func _open(skill: ActionDef = _bash()) -> void:
	host = SimulationHost.new()
	assert_true(host.start(1, ValidationResult.new(), 7, &"char_1", true))
	var actions := _lanes(&"sword")
	actions.append(skill)
	hero = _spawn(Combatant.Team.PLAYER, Vector2.ZERO, actions)
	var claw := _action(&"claw", ActionDef.NORMAL, &"claw")
	foe = _spawn(Combatant.Team.ENEMY, Vector2(30, 0), [claw])
	var ids: Array[StringName] = [BASH]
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


func test_a_queued_class_request_survives_and_starts_with_the_new_definition() -> void:
	_open()
	var actions := _lanes(&"saber")
	actions.append(_bash(&"saber", 11500))
	_use(BASH)
	assert_true(_swap(actions))  # phase 0 of the step that starts the request
	assert_eq(host.class_resource_amount(hero), 7000)
	assert_eq(host.actor_state(foe).hp(), 1000 - 115)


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
