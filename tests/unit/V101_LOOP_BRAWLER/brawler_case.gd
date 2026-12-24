extends GutTest
## W4-03 shared fixture: a Brawler (growth only, no gear or attributes) and still enemies with
## a chosen PDEF in a real typed host. Nothing live, saved or content-registered.

const PROFILE_RULE_ROW: StringName = &"brawler"
const NONE: Array[TypedStatContribution] = []
const FOE_AT := Vector2(30, 0)

var host: SimulationHost
var hero: ActorRef
var foes: Array[ActorRef] = []


func after_each() -> void:
	if host != null:
		host.stop()
	host = null


func _brawler_stats(level: int) -> StatBlock:
	var diag := ValidationResult.new()
	var out := StatCalculator.calculate_v101(V101ClassCatalog.profile(&"brawler"), level, NONE, diag)
	assert_true(diag.is_valid(), diag.summary())
	return out


func _compile(id: StringName, rank: int = 1, family: StringName = &"gloves") -> ClassSkillCompiler.Compiled:
	return ClassSkillCompiler.compile(&"brawler", id, rank, family)


func _normal(id: StringName, family: StringName) -> ActionDef:
	var def := ActionDef.new()
	def.action_id = id
	def.cooldown_group = id
	def.origin_family_id = family
	def.range_units = 80.0
	return def


func _spawn(team: Combatant.Team, position: Vector2, profile: ClassStatProfile, level: int,
		actions: Array[ActionDef], definition_id: StringName) -> ActorRef:
	var spawn := ActorSpawn.new()
	spawn.profile = profile
	spawn.level = level
	spawn.definition_id = definition_id
	spawn.team = team
	spawn.position = position
	spawn.action_definitions = actions
	spawn.normal_action_id = actions[0].action_id
	var diag := ValidationResult.new()
	var actor := host.register_actor(spawn, diag)
	assert_true(diag.is_valid(), diag.summary())
	return actor


## A hero at `level` holding `action` with a pool of exactly its cost and no regen, facing
## enemies at `positions`. Actor order, and so tie order, follows `positions`.
func _open(action: ActionDef, level: int = 31, positions: Array[Vector2] = [FOE_AT],
		foe_def: int = 2, foe_hp: int = 5000, definition_id: StringName = &"fixture") -> void:
	after_each()
	host = SimulationHost.new()
	assert_true(host.start(1, ValidationResult.new(), 7, &"char_1", true))
	hero = _spawn(Combatant.Team.PLAYER, Vector2.ZERO, V101ClassCatalog.profile(&"brawler"), level,
		[_normal(&"strike", action.origin_family_id), action], &"fixture")
	var base := StatBlock.create(foe_hp, 1, 0)
	base.physical_def = foe_def
	base.attack_speed = StatRegistry.BPS
	base.cast_speed = StatRegistry.BPS
	base.projectile_speed = StatRegistry.BPS
	foes = []
	for at: Vector2 in positions:
		foes.append(_spawn(Combatant.Team.ENEMY, at,
			ClassStatProfile.create(&"fixture", &"w4", base, StatBlock.new()), 1,
			[_normal(&"claw", &"claw")], definition_id))
	var ids: Array[StringName] = [action.action_id]
	assert_true(host.register_class_actions(hero, AttributeAllocation.RANK_1, ids,
		action.resource_id, V101ClassCatalog.RESOURCE_CAPACITY_X100, action.resource_cost, 0, 30))


## Casts once at the first enemy. Returns [ticks after start, foe index, damage] per hit;
## every miss and rejection of the cast fails the test.
func _cast(action: ActionDef) -> Array:
	assert_eq(host.submit_attack(AttackIntent.create(1, hero, foes[0], action.action_id)), &"")
	var hits: Array = []
	var started := -1
	for step: int in action.windup_ticks + action.recovery_ticks + 1:
		var result := host.step()
		assert_eq(result.rejections.size(), 0, "tick %d" % step)
		for event: SimEvent in result.events:
			if event.action_def_id != action.action_id:
				continue
			assert_ne(event.type, SimEvent.ACTION_MISSED, "tick %d" % step)
			if event.type == SimEvent.ACTION_STARTED:
				started = event.tick
			elif event.type == SimEvent.ATTACK_HIT:
				var index := -1
				for i: int in foes.size():
					if event.other_actor.equals(foes[i]) or event.actor.equals(foes[i]):
						index = i
				hits.append([event.tick - started, index, event.amount])
	return hits
