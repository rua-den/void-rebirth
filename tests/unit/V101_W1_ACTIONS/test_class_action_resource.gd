extends GutTest
## C05/C09/D22-D24 synthetic resource 100 / 30 / 20 / +1 per 60 ticks.
## No new class content, resource generation from kills or live host claim.

func _actor(id: int, team: Combatant.Team, pos: Vector2) -> Combatant:
	var base := StatBlock.create(300, 132, 32)
	base.magic_atk = 100
	base.magic_def = 15
	base.attack_speed = 10000
	base.cast_speed = 10000
	base.projectile_speed = 10000
	var profile := ClassStatProfile.create(&"fixture", &"w1", base, StatBlock.new())
	var rows: Array[TypedStatContribution] = []
	var diag := ValidationResult.new()
	var actor := Combatant.new()
	actor.state = ActorCombatState.create_v101(ActorRef.create(1, id), profile, 1, rows, diag)
	actor.team = team
	actor.position = pos
	assert_true(diag.is_valid(), diag.summary())
	return actor


func _actors() -> Dictionary:
	return {1: _actor(1, Combatant.Team.PLAYER, Vector2.ZERO), 2: _actor(2, Combatant.Team.ENEMY, Vector2(90, 0))}


func _active() -> ActionDef:
	var def := ActionDef.new()
	def.action_id = &"fixture_class_active"
	def.category = ActionDef.CLASS_ACTIVE
	def.delivery_kind = ActionDef.INSTANT
	def.damage_channel = DamageRequest.MAGIC
	def.speed_channel = StatRegistry.CAST_SPEED
	def.range_units = 90.0
	def.cooldown_group = &"fixture_class_active"
	def.cooldown_ticks = 60
	def.recovery_ticks = 1
	def.resource_id = &"fixture_resource"
	def.resource_cost = 20
	return def


func _register(scheduler: ActionScheduler, source: ActorRef, initial: int = 30) -> bool:
	var ids: Array[StringName] = [&"fixture_class_active"]
	return scheduler.register_class_actions(source, &"rank_1", ids, &"fixture_resource", 100, initial, 1, 60)


func _advance(scheduler: ActionScheduler, actors: Dictionary, first: int, last: int) -> Array[ActionInstance]:
	var releases: Array[ActionInstance] = []
	for tick: int in range(first, last + 1):
		var diag := ValidationResult.new()
		releases.append_array(scheduler.advance(tick, actors, diag))
		assert_true(diag.is_valid(), diag.summary())
	return releases


func _reject(scheduler: ActionScheduler, actors: Dictionary, tick: int, code: StringName) -> void:
	var diag := ValidationResult.new()
	assert_eq(scheduler.advance(tick, actors, diag).size(), 0)
	assert_true(diag.has_code(code), diag.summary())


func test_slot_cap_and_setup_validation() -> void:
	var scheduler := ActionScheduler.create(1, 9)
	var source := ActorRef.create(1, 1)
	var ids: Array[StringName] = [&"fixture_class_active", &"second", &"third"]
	assert_false(scheduler.register_class_actions(source, &"rank_1", ids, &"fixture_resource", 100, 30, 1, 60))
	ids = [&"fixture_class_active", &"fixture_class_active"]
	assert_false(scheduler.register_class_actions(source, &"rank_1", ids, &"fixture_resource", 100, 30, 1, 60))
	ids = [&"fixture_class_active", &"second"]
	assert_false(scheduler.register_class_actions(source, &"base", ids, &"fixture_resource", 100, 30, 1, 60))
	assert_false(scheduler.register_class_actions(source, &"rank_2", ids, &"fixture_resource", 100, 30, 1, 60))
	assert_false(scheduler.register_class_actions(source, &"rank_1", ids, &"fixture_resource", 100, 101, 1, 60))
	assert_false(scheduler.register_class_actions(source, &"rank_1", ids, &"fixture_resource", 100, 30, 1, 0))
	assert_false(_register(scheduler, ActorRef.create(2, 1)))
	assert_true(scheduler.register_class_actions(source, &"rank_1", ids, &"fixture_resource", 100, 30, 1, 60))
	ids.clear()
	assert_false(_register(scheduler, source, 100), "No replacement/refill.")
	assert_eq(scheduler.resource_amount(source), 30)
	var actors := _actors()
	assert_eq(scheduler.submit(source, ActorRef.create(1, 2), _active()), &"")
	assert_eq(_advance(scheduler, actors, 100, 100).size(), 1, "Loadout was detached.")


func test_class_active_start_debits_once_and_uses_shared_delivery() -> void:
	var actors := _actors()
	var scheduler := ActionScheduler.create(1, 9)
	var delivery := ActionDelivery.create(1, 9)
	var source: Combatant = actors[1]
	var target: Combatant = actors[2]
	assert_true(_register(scheduler, source.actor()))
	assert_eq(scheduler.submit(source.actor(), target.actor(), _active()), &"")
	assert_eq(scheduler.resource_amount(source.actor()), 30, "Enqueue spends nothing.")
	assert_eq(scheduler.submit(source.actor(), target.actor(), _active()), ActionScheduler.QUEUE_FULL)
	var releases := _advance(scheduler, actors, 100, 100)
	assert_eq(releases.size(), 1)
	assert_eq(scheduler.resource_amount(source.actor()), 10)
	assert_eq(scheduler.cooldown_ready_tick(source.actor(), &"fixture_class_active"), 160)
	var diag := ValidationResult.new()
	var outcomes := delivery.advance(100, releases, actors, diag)
	assert_true(diag.is_valid(), diag.summary())
	assert_eq(outcomes.size(), 1)
	assert_eq(target.state.hp(), 215, "100 magic ATK - 15 magic DEF.")
	assert_eq(scheduler.advance(100, actors, diag).size(), 0)
	assert_eq(scheduler.resource_amount(source.actor()), 10, "Duplicate tick spends nothing.")


func test_cooldown_and_insufficient_resource_reject_without_debit() -> void:
	var actors := _actors()
	var scheduler := ActionScheduler.create(1, 9)
	var source := ActorRef.create(1, 1)
	var target := ActorRef.create(1, 2)
	assert_true(_register(scheduler, source))
	scheduler.submit(source, target, _active())
	_advance(scheduler, actors, 100, 100)
	scheduler.submit(source, target, _active())
	_reject(scheduler, actors, 101, IntentRejection.ON_COOLDOWN)
	assert_eq(scheduler.resource_amount(source), 10)
	_advance(scheduler, actors, 102, 159)
	assert_eq(scheduler.resource_amount(source), 10)
	scheduler.submit(source, target, _active())
	_reject(scheduler, actors, 160, ClassActionState.INSUFFICIENT_RESOURCE)
	assert_eq(scheduler.resource_amount(source), 11, "Only periodic regeneration applied.")
	assert_eq(scheduler.cooldown_ready_tick(source, &"fixture_class_active"), 0)


func test_unloaded_wrong_resource_and_invalid_target_reject() -> void:
	var actors := _actors()
	var scheduler := ActionScheduler.create(1, 9)
	var source := ActorRef.create(1, 1)
	var target := ActorRef.create(1, 2)
	assert_true(_register(scheduler, source))
	var bad := _active()
	bad.action_id = &"not_learned_or_loaded"
	scheduler.submit(source, target, bad)
	_reject(scheduler, actors, 100, ClassActionState.NOT_LOADED)
	bad = _active()
	bad.resource_id = &"other_resource"
	scheduler.submit(source, target, bad)
	_reject(scheduler, actors, 101, ClassActionState.WRONG_RESOURCE)
	var enemy: Combatant = actors[2]
	enemy.position = Vector2(91, 0)
	scheduler.submit(source, target, _active())
	_reject(scheduler, actors, 102, IntentRejection.OUT_OF_REACH)
	assert_eq(scheduler.resource_amount(source), 30)
	assert_eq(scheduler.cooldown_ready_tick(source, &"fixture_class_active"), 0)


func test_weapon_active_is_cooldown_only_and_cancel_does_not_refund() -> void:
	var actors := _actors()
	var scheduler := ActionScheduler.create(1, 9)
	var source := ActorRef.create(1, 1)
	var target := ActorRef.create(1, 2)
	assert_true(_register(scheduler, source))
	var weapon := _active()
	weapon.category = ActionDef.WEAPON_ACTIVE
	weapon.action_id = &"fixture_wand_active"
	weapon.origin_family_id = &"wand"
	weapon.cooldown_group = &"wand_active"
	weapon.resource_id = &""
	weapon.resource_cost = 0
	scheduler.submit(source, target, weapon)
	assert_eq(_advance(scheduler, actors, 100, 100).size(), 1)
	assert_eq(scheduler.resource_amount(source), 30)
	assert_eq(scheduler.cooldown_ready_tick(source, &"wand_active"), 160)
	var class_action := _active()
	class_action.windup_ticks = 12
	class_action.cancel_windows = [Vector2i(5, 6)]
	class_action.cancel_successors = [ActionDef.NO_SUCCESSOR]
	scheduler.submit(source, target, class_action)
	assert_eq(_advance(scheduler, actors, 101, 105).size(), 0)
	assert_eq(scheduler.resource_amount(source), 10)
	assert_eq(scheduler.cancel(source, 106), &"")
	assert_eq(scheduler.resource_amount(source), 10)
	assert_eq(scheduler.cooldown_ready_tick(source, &"fixture_class_active"), 161)
	assert_eq(_advance(scheduler, actors, 106, 114).size(), 0)


func test_regen_cap_attempt_scope_and_cleanup() -> void:
	var actors := _actors()
	var scheduler := ActionScheduler.create(1, 9)
	var source := ActorRef.create(1, 1)
	assert_true(_register(scheduler, source, 99))
	_advance(scheduler, actors, 100, 159)
	assert_eq(scheduler.resource_amount(source), 99)
	_advance(scheduler, actors, 160, 220)
	assert_eq(scheduler.resource_amount(source), 100)
	assert_false(_register(scheduler, ActorRef.create(1, 2)), "No mid-attempt registration.")
	assert_eq(scheduler.resource_amount(ActorRef.create(2, 1)), -1)
	scheduler.forget_actor(source)
	assert_eq(scheduler.resource_amount(source), -1)
	assert_false(_register(scheduler, source))
	var retry := ActionScheduler.create(1, 10)
	assert_eq(retry.resource_amount(source), -1)
	assert_true(_register(retry, source))
	assert_eq(retry.resource_amount(source), 30)
