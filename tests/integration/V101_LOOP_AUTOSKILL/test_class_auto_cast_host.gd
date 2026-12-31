extends GutTest
## V101-D63: class slots auto-cast through the real typed host, scheduler and delivery. Every
## action, value and actor is synthetic; the shapes follow the wave 3 table.

const Tactics = preload("res://game/application/simulation/tactics_phase.gd")
const TacticsRules = preload("res://game/controllers/idle/tactics_rules.gd")

const SLASH: StringName = &"slash"    # cone 90 degrees, 70
const RING: StringName = &"ring"      # ring 40..110 on the caster
const CRY: StringName = &"cry"        # self
const WEAPON: StringName = &"weapon"
const STRIKE: StringName = &"strike"

var host: SimulationHost
var hero: ActorRef
var _gate := true


func after_each() -> void:
	if host != null:
		host.stop()
	host = null
	_gate = true


func _action(id: StringName, category: StringName, family: StringName = &"sword") -> ActionDef:
	var def := ActionDef.new()
	def.action_id = id
	def.cooldown_group = id
	def.category = category
	def.origin_family_id = family
	def.range_units = 200.0
	def.recovery_ticks = 1
	if category == ActionDef.CLASS_ACTIVE:
		def.resource_id = &"rage"
		def.resource_cost = 3000
		def.cooldown_ticks = 300
	return def


func _area(id: StringName, shape: ImpactShape, windup: int = 14) -> ActionDef:
	var def := _action(id, ActionDef.CLASS_ACTIVE)
	def.delivery_kind = ActionDef.INSTANT
	def.windup_ticks = windup
	def.recovery_ticks = 20
	def.area_shape = shape
	def.area_center_source = true
	def.area_max_targets = 8
	return def


func _slash() -> ActionDef:
	return _area(SLASH, ImpactShape.cone(Vector2.ZERO, Vector2.RIGHT, 70.0, 90.0))


func _ring() -> ActionDef:
	return _area(RING, ImpactShape.ring(Vector2.ZERO, 40.0, 110.0), 24)


func _cry() -> ActionDef:
	var def := _action(CRY, ActionDef.CLASS_ACTIVE)
	def.delivery_kind = ActionDef.SELF
	def.coefficient_bps = 0
	def.windup_ticks = 4
	def.recovery_ticks = 12
	def.statuses = [StatusDef.create(StatusDef.HASTE, 1200, 480)]
	return def


func _spawn(team: Combatant.Team, position: Vector2, actions: Array[ActionDef],
		primary: EffectivePrimarySnapshot = null) -> ActorRef:
	var base := StatBlock.create(100000, 100, 0)
	base.attack_speed = 10000
	base.cast_speed = 10000
	base.projectile_speed = 10000
	base.move_speed = 600.0
	var spawn := ActorSpawn.new()
	spawn.profile = ClassStatProfile.create(&"fixture", &"w3", base, StatBlock.new())
	spawn.definition_id = &"fixture"
	spawn.character_id = &"char_1" if team == Combatant.Team.PLAYER else &""
	spawn.team = team
	spawn.position = position
	spawn.action_definitions = actions
	spawn.normal_action_id = actions[0].action_id
	spawn.effective_primary = primary
	var diag := ValidationResult.new()
	var actor := host.register_actor(spawn, diag)
	assert_true(diag.is_valid(), diag.summary())
	return actor


func _foe(position: Vector2) -> ActorRef:
	return _spawn(Combatant.Team.ENEMY, position, [_action(&"claw", ActionDef.NORMAL, &"claw")])


## Hero with `skills` in slot order (none registers no pool), a weapon active and foes at
## `positions`; the first foe is the controller target.
func _open(skills: Array, positions: Array, rage: int = 10000, weapon_cooldown: int = 1000,
		autocast: bool = true) -> Array[ActorRef]:
	after_each()
	host = SimulationHost.new()
	assert_true(host.start(1, ValidationResult.new(), 7, &"char_1", true))
	var diag := ValidationResult.new()
	var allocation := AttributeAllocation.restore(8, &"base", AttributeAllocation.earned_for(8, &"base"),
		{&"str": 0, &"agi": 0, &"vit": 0, &"int": 0}, AttributeAllocation.earned_for(8, &"base"), diag)
	var weapon := _action(WEAPON, ActionDef.WEAPON_ACTIVE)
	weapon.cooldown_ticks = weapon_cooldown
	var actions: Array[ActionDef] = [_action(STRIKE, ActionDef.NORMAL), weapon]
	var ids: Array[StringName] = []
	for skill: ActionDef in skills:
		actions.append(skill)
		ids.append(skill.action_id)
	hero = _spawn(Combatant.Team.PLAYER, Vector2.ZERO, actions,
		V101W2BaseWeaponContent.resolve_equipped_passive(&"sword", allocation, diag).primary_snapshot())
	var foes: Array[ActorRef] = []
	for position: Vector2 in positions:
		foes.append(_foe(position))
		if foes.size() == 1:
			host.acquire_target(hero, TargetPolicy.any())
	if not ids.is_empty():
		assert_true(host.register_class_actions(hero, &"rank_1", ids, &"rage", 10000, rage, 0, 30))
	if autocast:
		assert_true(host.set_weapon_active_autocast(hero, func() -> bool: return _gate))
	return foes


func _started(result: StepResult) -> Array:
	return result.events.filter(func(event: SimEvent) -> bool:
		return event.type == SimEvent.ACTION_STARTED and event.actor.actor_id == hero.actor_id).map(
		func(event: SimEvent) -> StringName: return event.action_def_id)


## [tick, action id] of every hero start over `ticks` steps.
func _casts(ticks: int) -> Array:
	var casts: Array = []
	for i: int in ticks:
		var result := host.step()
		assert_eq(result.rejections, [] as Array[IntentRejection])
		for id: StringName in _started(result):
			casts.append([result.tick, id])
	return casts


func _rage() -> int:
	return host.class_resource_amount(hero)


func _place(actor: ActorRef, position: Vector2) -> void:
	host._combatants[actor.actor_id].position = position


func test_a_cone_skill_casts_only_with_a_hostile_inside() -> void:
	_open([_slash()], [Vector2(60, 0)], 3000)
	assert_eq(_started(host.step()), [SLASH])
	assert_eq(_rage(), 0)
	_open([_slash()], [Vector2(80, 0)], 3000)
	assert_eq(_started(host.step()), [WEAPON], "out of the cone: the weapon active may cast")
	assert_eq(_rage(), 3000)


func test_the_ring_ignores_enemies_inside_its_inner_radius() -> void:
	_open([_ring()], [Vector2(30, 0)])
	assert_eq(_started(host.step()), [WEAPON])
	_open([_ring()], [Vector2(41, 0)])
	assert_eq(_started(host.step()), [RING])


func test_the_controller_target_wins_inside_the_shape_else_the_nearest_inside() -> void:
	# [controller target, other positions] -> index of the submitted target.
	for row: Array in [
		[[Vector2(60, 0), Vector2(20, 0)], 0],
		[[Vector2(90, 0), Vector2(65, 0), Vector2(0, 50)], 2],
		[[Vector2(90, 0), Vector2(0, 50), Vector2(50, 0)], 1],
	]:
		var foes := _open([_slash()], row[0])
		var result := host.step()
		assert_eq(result.events[0].other_actor.actor_id, foes[row[1]].actor_id, str(row))


func test_no_controller_target_casts_no_class_skill() -> void:
	var foes := _open([_cry(), _slash()], [Vector2(60, 0)])
	host._combatants[hero.actor_id].target = ActorRef.none()
	assert_eq(_casts(10), [])
	host.acquire_target(hero, TargetPolicy.any())
	assert_eq(_casts(1), [[10, CRY]])
	assert_eq(foes.size(), 1)


func test_slot_one_then_slot_two_then_the_weapon_active_one_per_tick() -> void:
	_open([_cry(), _slash()], [Vector2(60, 0)])
	assert_eq(_casts(60), [[0, CRY], [16, SLASH], [47, WEAPON]], "the Haste shortens the slash")
	_open([_slash(), _cry()], [Vector2(60, 0)])
	assert_eq(_casts(60), [[0, SLASH], [34, CRY], [50, WEAPON]])
	assert_eq(_rage(), 4000)


func test_a_slot_that_cannot_cast_is_skipped_and_nothing_is_saved_for_it() -> void:
	var dear := _slash()
	dear.resource_cost = 9000
	_open([dear, _cry()], [Vector2(60, 0)], 3000)
	assert_eq(_casts(1), [[0, CRY]])
	assert_eq(_rage(), 0)
	_open([_slash()], [Vector2(60, 0)], 2999)
	assert_eq(_casts(1), [[0, WEAPON]])


func test_the_cooldown_blocks_the_slot_until_it_ends() -> void:
	# The Haste ends before the cooldown does, so only the cooldown holds the slot (V101-D72).
	var cry := _cry()
	cry.statuses[0].duration_ticks = 200
	_open([cry], [Vector2(60, 0)], 10000, 100000)
	assert_eq(_casts(301), [[0, CRY], [16, WEAPON], [300, CRY]])
	assert_eq(_rage(), 4000)


func test_a_slot_takes_a_queued_weapon_active_and_waits_for_the_recovery() -> void:
	_open([_cry()], [Vector2(60, 0)], 0, 0)
	assert_eq(_casts(1), [[0, WEAPON]])
	var long := _action(&"long", ActionDef.NORMAL)
	long.recovery_ticks = 20
	host._bound_actions[hero.actor_id][&"long"] = long
	host.set_weapon_active_autocast(hero, Callable())
	var foe: ActorRef = host._combatants[hero.actor_id].target
	assert_eq(host.submit_attack(AttackIntent.create(1, hero, foe, &"long")), &"")
	host.step()
	host.set_weapon_active_autocast(hero, func() -> bool: return true)
	host.step()
	assert_eq(host._scheduler.pending_category(hero), ActionDef.WEAPON_ACTIVE)
	host._scheduler._class_actions[hero.actor_id]._amount = 3000
	host.step()
	assert_eq(host._scheduler.pending_category(hero), ActionDef.CLASS_ACTIVE)
	assert_eq(_casts(20)[0], [21, CRY])


func test_the_area_check_is_made_on_the_tick_the_cast_starts() -> void:
	var foes := _open([_slash()], [Vector2(60, 0)], 0, 100000)
	_casts(1)
	var long := _action(&"long", ActionDef.NORMAL)
	long.recovery_ticks = 20
	host._bound_actions[hero.actor_id][&"long"] = long
	assert_eq(host.submit_attack(AttackIntent.create(1, hero, foes[0], &"long")), &"")
	host.step()
	host._scheduler._class_actions[hero.actor_id]._amount = 3000
	host.step()
	assert_eq(host._scheduler.pending_category(hero), ActionDef.CLASS_ACTIVE, "reserved while busy")
	_place(foes[0], Vector2(80, 0))
	assert_eq(_casts(30), [])
	assert_eq(_rage(), 3000, "nothing was paid for the withdrawn request")


func test_a_closed_gate_and_a_stun_cast_nothing() -> void:
	var foes := _open([_cry()], [Vector2(60, 0)])
	_gate = false
	assert_eq(_casts(5), [])
	_gate = true
	host._scheduler.stun(hero, host.tick() + 2)
	for i: int in 3:
		assert_eq(_started(host.step()), [])
	assert_eq(_started(host.step()), [CRY])
	assert_eq(foes.size(), 1)


func test_a_controller_normal_does_not_take_a_reserved_slot() -> void:
	var foes := _open([_cry()], [Vector2(60, 0)], 0, 100000)
	_casts(1)
	var long := _action(&"long", ActionDef.NORMAL)
	long.recovery_ticks = 20
	host._bound_actions[hero.actor_id][&"long"] = long
	assert_eq(host.submit_attack(AttackIntent.create(1, hero, foes[0], &"long")), &"")
	host.step()
	host._scheduler._class_actions[hero.actor_id]._amount = 3000
	host.add_source(SpamSource.new(hero, foes[0]))
	assert_eq(_casts(20), [[21, CRY]], "no normal slips in and no rejection is recorded")


class SpamSource extends IntentSource:
	var actor: ActorRef
	var target: ActorRef
	var sequence: int = 100

	func _init(p_actor: ActorRef, p_target: ActorRef) -> void:
		actor = p_actor
		target = p_target

	func produce(_query: ControllerTargetQuery, _view: SimulationSnapshot) -> IntentBatch:
		var batch := IntentBatch.new()
		sequence += 1
		batch.attacks.append(AttackIntent.create(sequence, actor, target))
		return batch


func test_the_accessor_reports_id_cost_cooldown_and_readiness_per_slot() -> void:
	_open([_cry(), _slash()], [Vector2(80, 0)], 3000, 1000, false)
	assert_eq(host.class_action_status(hero), [
		{"skill_id": CRY, "cost_x100": 3000, "cooldown_remaining": 0, "cooldown_total": 300, "ready": true},
		{"skill_id": SLASH, "cost_x100": 3000, "cooldown_remaining": 0, "cooldown_total": 300, "ready": false},
	] as Array[Dictionary], "no victim in the cone")
	var foe: ActorRef = host._combatants[hero.actor_id].target
	_place(foe, Vector2(60, 0))
	assert_true(host.class_action_status(hero)[1].ready)
	assert_eq(host.submit_attack(AttackIntent.create(1, hero, foe, SLASH)), &"")
	host.step()
	var rows := host.class_action_status(hero)
	assert_eq([rows[1].cooldown_remaining, rows[1].ready], [299, false])
	assert_eq(rows[0].ready, false, "not enough resource")
	assert_eq(host.class_action_status(foe), [] as Array[Dictionary])
	_open([], [Vector2(60, 0)])
	assert_eq(host.class_action_status(hero), [] as Array[Dictionary])


## Queues a request by hand behind a long normal while auto-cast is off.
func _busy_hero(foe: ActorRef) -> void:
	var long := _action(&"long", ActionDef.NORMAL)
	long.recovery_ticks = 20
	host._bound_actions[hero.actor_id][&"long"] = long
	assert_eq(host.submit_attack(AttackIntent.create(1, hero, foe, &"long")), &"")
	host.step()


func test_a_manual_request_survives_the_auto_withdraw() -> void:
	# The class withdraw runs every tick; a slot that can cast also withdraws the weapon lane.
	for category: StringName in [ActionDef.CLASS_ACTIVE, ActionDef.WEAPON_ACTIVE]:
		var foes := _open([_cry(), _slash()], [Vector2(60, 0)], 0, 0, false)
		_busy_hero(foes[0])
		host._scheduler._class_actions[hero.actor_id]._amount = 10000
		if category == ActionDef.CLASS_ACTIVE:
			assert_eq(host.submit_attack(AttackIntent.create(2, hero, foes[0], SLASH)), &"")
			host.step()
		else:
			assert_eq(host.request_equipped_weapon_active(hero), &"")
		assert_eq(host._scheduler.pending_category(hero), category)
		assert_true(host.set_weapon_active_autocast(hero, func() -> bool: return true))
		var casts := _casts(25)
		assert_false(casts.is_empty(), category)
		assert_eq(casts[0][1], SLASH if category == ActionDef.CLASS_ACTIVE else WEAPON, category)


func _pending() -> ActionInstance:
	return host._scheduler._pending.get(hero.actor_id)


## Hero busy behind a long normal with the auto-caster's request queued: the class slot when
## `rage` covers it, else the weapon active.
func _auto_queued(rage: int, category: StringName, long_def: ActionDef = null) -> Array[ActorRef]:
	var foes := _open([_cry()], [Vector2(60, 0)], 0, 1000, false)
	var long := long_def if long_def != null else _action(&"long", ActionDef.NORMAL)
	long.recovery_ticks = 20
	host._bound_actions[hero.actor_id][long.action_id] = long
	assert_eq(host.submit_attack(AttackIntent.create(1, hero, foes[0], long.action_id)), &"")
	host.step()
	host._scheduler._class_actions[hero.actor_id]._amount = rage
	assert_true(host.set_weapon_active_autocast(hero, func() -> bool: return _gate))
	host.step()
	assert_eq(host._scheduler.pending_category(hero), category)
	return foes


func test_a_manual_press_replaces_an_auto_queued_class_slot() -> void:
	_auto_queued(3000, ActionDef.CLASS_ACTIVE)
	assert_eq(host.request_equipped_weapon_active(hero), &"")
	var manual := _pending()
	assert_eq(manual.definition.category, ActionDef.WEAPON_ACTIVE)
	assert_eq(host.request_equipped_weapon_active(hero), ActionScheduler.QUEUE_FULL)
	assert_eq(_rage(), 3000, "nothing was paid for the replaced slot")
	assert_eq(host.class_action_status(hero)[0].cooldown_remaining, 0)
	for i: int in 3:
		assert_eq(_started(host.step()), [])
		assert_true(is_same(_pending(), manual), "the auto-caster leaves the manual request")
	var casts := _casts(40)
	assert_eq(casts.map(func(row: Array) -> StringName: return row[1]), [WEAPON, CRY])
	assert_eq(_rage(), 0)


func test_a_manual_press_over_an_auto_queued_weapon_active_starts_exactly_one() -> void:
	_auto_queued(0, ActionDef.WEAPON_ACTIVE)
	var automatic := _pending()
	assert_eq(host.request_equipped_weapon_active(hero), &"")
	assert_false(is_same(_pending(), automatic), "now the manual request")
	assert_eq(host.request_equipped_weapon_active(hero), ActionScheduler.QUEUE_FULL)
	assert_eq(_casts(60).map(func(row: Array) -> StringName: return row[1]), [WEAPON])


func test_a_stunned_press_keeps_the_auto_request() -> void:
	for row: Array in [[3000, ActionDef.CLASS_ACTIVE], [0, ActionDef.WEAPON_ACTIVE]]:
		_auto_queued(row[0], row[1])
		var automatic := _pending()
		host._scheduler.stun(hero, host.tick() + 5)
		assert_eq(host.request_equipped_weapon_active(hero), ActionScheduler.STUNNED)
		assert_true(is_same(_pending(), automatic), str(row))
		assert_true(is_same(host._scheduler._auto_pending[hero.actor_id], automatic), str(row))


func test_a_cancel_denied_press_keeps_the_auto_request() -> void:
	var long := _action(&"long", ActionDef.NORMAL)
	long.cancel_windows = [Vector2i(0, 20)]
	long.cancel_successors = [ActionDef.CLASS_ACTIVE]
	_auto_queued(3000, ActionDef.CLASS_ACTIVE, long)
	var automatic := _pending()
	assert_eq(host._scheduler.cancel(hero, host.tick()), &"")
	assert_eq(host.request_equipped_weapon_active(hero), ActionScheduler.CANCEL_DENIED)
	assert_true(is_same(_pending(), automatic))
	assert_true(is_same(host._scheduler._auto_pending[hero.actor_id], automatic))


func test_a_manual_press_never_replaces_a_controller_or_manual_request() -> void:
	# A controller normal, then a manually requested class slot.
	for id: StringName in [STRIKE, CRY]:
		var foes := _open([_cry()], [Vector2(60, 0)], 3000, 1000, false)
		_busy_hero(foes[0])
		assert_eq(host.submit_attack(AttackIntent.create(2, hero, hero if id == CRY else foes[0], id)), &"")
		var queued := _pending()
		assert_eq(host.request_equipped_weapon_active(hero), ActionScheduler.QUEUE_FULL, id)
		assert_true(is_same(_pending(), queued), id)
		assert_true(host.set_weapon_active_autocast(hero, func() -> bool: return true))
		assert_eq(host.request_equipped_weapon_active(hero), ActionScheduler.QUEUE_FULL, id)
		assert_true(is_same(_pending(), queued), id)


## Current rule, recorded: a displaced Sword weapon active is not remembered; it is requested
## again on the first tick it is eligible and no slot can cast.
func test_a_displaced_weapon_active_is_requested_again_when_no_slot_can_cast() -> void:
	var foes := _auto_queued(0, ActionDef.WEAPON_ACTIVE)
	host._scheduler._class_actions[hero.actor_id]._amount = 3000
	host.step()
	assert_eq(host._scheduler.pending_category(hero), ActionDef.CLASS_ACTIVE, "displaced")
	host.step()
	assert_eq(host._scheduler.pending_category(hero), ActionDef.CLASS_ACTIVE, "the slot can still cast")
	host._scheduler._class_actions[hero.actor_id]._amount = 0
	host.step()
	assert_eq(host._scheduler.pending_category(hero), ActionDef.WEAPON_ACTIVE)
	assert_eq(_pending().target.actor_id, foes[0].actor_id)


func test_start_rows_carry_the_action_category() -> void:
	var foes := _open([_cry(), _slash()], [Vector2(60, 0)])
	var events: Array[Dictionary] = []
	for i: int in 60:
		events.append_array(CombatVisualProjection.resolved_events(host.step()))
	host.set_weapon_active_autocast(hero, Callable())
	for i: int in 60:
		host.step()
	assert_eq(host.submit_attack(AttackIntent.create(1, hero, foes[0], STRIKE)), &"")
	events.append_array(CombatVisualProjection.resolved_events(host.step()))
	var started: Dictionary = {}
	for row: Dictionary in events:
		if row["type"] == SimEvent.ACTION_STARTED:
			started[row["action_def_id"]] = row["action_category"]
		else:
			assert_false(row.has("action_category"), str(row["type"]))
	assert_eq(started, {CRY: ActionDef.CLASS_ACTIVE, SLASH: ActionDef.CLASS_ACTIVE,
		WEAPON: ActionDef.WEAPON_ACTIVE, STRIKE: ActionDef.NORMAL})
	assert_gt(events.size(), started.size(), "non-start rows were checked")


## The whole event stream of a seeded run, driven by the playback accumulator at one speed.
func _trace(speed: int, skills: Array, ticks: int) -> Array:
	_open(skills, [Vector2(60, 0), Vector2(0, 45)], 10000, 90)
	var clock := FixedStepAccumulator.new()
	assert_true(clock.set_time_scale(speed, true))
	var trace: Array = []
	while host.tick() < ticks:
		for i: int in clock.advance(1.0 / 60.0):
			if host.tick() >= ticks:
				break
			var result := host.step()
			for event: SimEvent in result.events:
				trace.append([result.tick, event.type, event.action_def_id, event.amount,
					event.actor.actor_id, event.other_actor.actor_id])
	return trace


func test_the_trace_is_the_same_at_one_to_four_times_speed() -> void:
	var one := _trace(1, [_cry(), _slash()], 400)
	assert_gt(one.size(), 6)
	for speed: int in [2, 3, 4]:
		assert_eq(_trace(speed, [_cry(), _slash()], 400), one, "%dx" % speed)


func test_an_empty_pool_changes_no_trace() -> void:
	var without := _trace(1, [], 200)
	_open([], [Vector2(60, 0), Vector2(0, 45)], 10000, 90)
	var none: Array[StringName] = []
	assert_true(host.register_class_actions(hero, &"rank_1", none, &"rage", 10000, 10000, 0, 30))
	var pooled: Array = []
	for i: int in 200:
		var result := host.step()
		for event: SimEvent in result.events:
			pooled.append([result.tick, event.type, event.action_def_id, event.amount,
				event.actor.actor_id, event.other_actor.actor_id])
	assert_eq(pooled, without)
	assert_false(host._scheduler.has_class_slots(hero))


## Four cone skills of 2000 rage each, `rank_3` slots, and the hero's starts over three seconds.
func _four_slot_casts(rules: Variant) -> Array:
	var skills: Array[ActionDef] = []
	for id: StringName in [&"one", &"two", &"three", &"four"]:
		var def := _slash()
		def.action_id = id
		def.cooldown_group = id
		def.resource_cost = 2000
		skills.append(def)
	after_each()
	_open_ranked(skills)
	var tactics: Tactics = null if rules == null else Tactics.new({"auto": true,
		"preference": "balanced", "custom_rules": rules})
	assert_true(host.set_weapon_active_autocast(hero, func() -> bool: return true, tactics))
	return _casts(180).map(func(entry: Array) -> StringName: return entry[1]).filter(
		func(id: StringName) -> bool: return id != STRIKE)


func _open_ranked(skills: Array[ActionDef]) -> void:
	host = SimulationHost.new()
	assert_true(host.start(1, ValidationResult.new(), 7, &"char_1", true))
	var diag := ValidationResult.new()
	var allocation := AttributeAllocation.restore(8, &"base", AttributeAllocation.earned_for(8, &"base"),
		{&"str": 0, &"agi": 0, &"vit": 0, &"int": 0}, AttributeAllocation.earned_for(8, &"base"), diag)
	var weapon := _action(WEAPON, ActionDef.WEAPON_ACTIVE)
	weapon.cooldown_ticks = 1000
	var actions: Array[ActionDef] = [_action(STRIKE, ActionDef.NORMAL), weapon]
	var ids: Array[StringName] = []
	for skill: ActionDef in skills:
		actions.append(skill)
		ids.append(skill.action_id)
	hero = _spawn(Combatant.Team.PLAYER, Vector2.ZERO, actions,
		V101W2BaseWeaponContent.resolve_equipped_passive(&"sword", allocation, diag).primary_snapshot())
	_foe(Vector2(60, 0))
	host.acquire_target(hero, TargetPolicy.any())
	assert_true(host.register_class_actions(hero, &"rank_3", ids, &"rage", 10000, 10000, 0, 30))


## V101-D97: slots 1 to 4 in order, then the weapon active, by the plain auto-cast and by the
## tactics fallback alike.
func test_four_slots_cast_in_slot_order_before_the_weapon() -> void:
	for rules: Variant in [null, []]:
		assert_eq(_four_slot_casts(rules), [&"one", &"two", &"three", &"four", WEAPON], str(rules))


## A rule for slot 4 names it, and slot 3 no longer lands on the weapon key.
func test_tactics_rules_name_the_third_and_fourth_slots() -> void:
	var rows: Array = [{"id": "r1", "enabled": true, "when": [TacticsRules.clause("target_is", "any")],
			"then": TacticsRules.clause("cast", "class_4")},
		{"id": "r2", "enabled": true, "when": [TacticsRules.clause("slot_ready", "class_3")],
			"then": TacticsRules.clause("cast", "class_3")}]
	assert_true(TacticsRules.valid({"auto": true, "preference": "balanced", "custom_rules": rows}, true))
	assert_eq(_four_slot_casts(rows), [&"four", &"three", &"one", &"two", WEAPON])


func test_a_two_slot_rule_set_saved_before_slots_three_and_four_still_loads() -> void:
	var saved := {"auto": true, "preference": "balanced", "custom_rules": [{"id": "r1", "enabled": true,
		"when": [{"type": "slot_ready", "slot": "class_2"}], "then": {"type": "cast", "slot": "weapon"}}]}
	assert_true(TacticsRules.valid(saved, true))
	for profession: String in ["warrior", "archer", "wizard", "brawler", "assassin"]:
		assert_true(TacticsRules.valid({"auto": true, "preference": "balanced",
			"custom_rules": TacticsRules.defaults(profession)}, true), profession)
