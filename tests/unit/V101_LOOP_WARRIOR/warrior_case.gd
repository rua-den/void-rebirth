extends GutTest
## W3-09 shared fixture: a Lv.31 Warrior (growth only, no gear or attributes) and one still
## enemy with PDEF 2 in a real typed host. Nothing live, saved or content-registered.

const FOE_DEF: int = 2
const FOE_AT := Vector2(60, 0)
const NONE: Array[TypedStatContribution] = []

var host: SimulationHost
var hero: ActorRef
var foe: ActorRef


func after_each() -> void:
	if host != null:
		host.stop()
	host = null


func _warrior_stats(level: int, rows: Array[TypedStatContribution] = NONE) -> StatBlock:
	var diag := ValidationResult.new()
	var out := StatCalculator.calculate_v101(V101ClassCatalog.profile(&"warrior"), level, rows, diag)
	assert_true(diag.is_valid(), diag.summary())
	return out


func _normal(id: StringName, family: StringName) -> ActionDef:
	var def := ActionDef.new()
	def.action_id = id
	def.cooldown_group = id
	def.origin_family_id = family
	def.range_units = 80.0
	return def


func _spawn(team: Combatant.Team, position: Vector2, profile: ClassStatProfile, level: int,
		actions: Array[ActionDef]) -> ActorRef:
	var spawn := ActorSpawn.new()
	spawn.profile = profile
	spawn.level = level
	spawn.definition_id = &"fixture"
	spawn.team = team
	spawn.position = position
	spawn.action_definitions = actions
	spawn.normal_action_id = actions[0].action_id
	var diag := ValidationResult.new()
	var actor := host.register_actor(spawn, diag)
	assert_true(diag.is_valid(), diag.summary())
	return actor


## A hero holding `action`, with a pool of exactly its cost and no regen.
func _open(action: ActionDef) -> void:
	after_each()
	host = SimulationHost.new()
	assert_true(host.start(1, ValidationResult.new(), 7, &"char_1", true))
	hero = _spawn(Combatant.Team.PLAYER, Vector2.ZERO, V101ClassCatalog.profile(&"warrior"), 31,
		[_normal(&"strike", action.origin_family_id), action])
	var base := StatBlock.create(5000, 1, 0)
	base.physical_def = FOE_DEF
	base.attack_speed = StatRegistry.BPS
	base.cast_speed = StatRegistry.BPS
	base.projectile_speed = StatRegistry.BPS
	foe = _spawn(Combatant.Team.ENEMY, FOE_AT,
		ClassStatProfile.create(&"fixture", &"w3", base, StatBlock.new()), 1,
		[_normal(&"claw", &"claw")])
	var ids: Array[StringName] = [action.action_id]
	assert_true(host.register_class_actions(hero, AttributeAllocation.RANK_1, ids,
		action.resource_id, V101ClassCatalog.RESOURCE_CAPACITY_X100, action.resource_cost, 0, 30))


## Casts once and returns [ticks after the start tick, damage] for each of its hits.
func _cast(action: ActionDef) -> Array:
	assert_eq(host.submit_attack(AttackIntent.create(1, hero, foe, action.action_id)), &"")
	var hits: Array = []
	var started := -1
	for step: int in action.windup_ticks + action.recovery_ticks + 1:
		var result := host.step()
		for event: SimEvent in result.events:
			if event.action_def_id != action.action_id:
				continue
			if event.type == SimEvent.ACTION_STARTED:
				started = event.tick
			elif event.type == SimEvent.ATTACK_HIT:
				hits.append([event.tick - started, event.amount])
	return hits
