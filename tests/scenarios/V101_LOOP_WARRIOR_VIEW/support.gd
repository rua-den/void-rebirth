extends RefCounted
## A real typed host drives a real ArenaView through the real projection, in the order the
## live game delivers them: snapshot first, then the tick's resolved rows. Actors, positions
## and stats are synthetic mockup values.

const HERO_HP: int = 100000
const RAGE: int = 10000
const CRY: StringName = &"synthetic_cry"
const COMPILED: Array[StringName] = [&"warrior_whirl", &"warrior_rending_slash",
	&"warrior_earthsplitter", &"warrior_seismic_ring"]

var host := SimulationHost.new()
var arena := ArenaView.new()
var projection := CombatVisualProjection.new()
var hero: ActorRef
var foes: Array[ActorRef] = []
## Every row the arena received, in order.
var rows: Array[Dictionary] = []
var _intent: int = 0


func _init(parent: Node) -> void:
	parent.add_child(arena)
	arena.set_typed_player_family(&"sword")


## The compiled class active, or the synthetic self-cast (War Cry does not compile yet).
static func action(skill_id: StringName) -> ActionDef:
	if skill_id != CRY:
		return ClassSkillCompiler.compile(&"warrior", skill_id, 1, &"sword").action
	var def := _plain(CRY, ActionDef.CLASS_ACTIVE, &"sword")
	def.delivery_kind = ActionDef.SELF
	def.coefficient_bps = 0
	def.range_units = 0.0
	def.windup_ticks = 4
	def.recovery_ticks = 12
	def.resource_id = V101SkillCatalog.find(&"warrior_war_cry").resource_id
	def.resource_cost = 3000
	def.statuses = [StatusDef.create(StatusDef.HASTE, 1200, 480)]
	return def


static func _plain(id: StringName, category: StringName, family: StringName) -> ActionDef:
	var def := ActionDef.new()
	def.action_id = id
	def.cooldown_group = id
	def.category = category
	def.origin_family_id = family
	def.range_units = 400.0
	def.recovery_ticks = 1
	return def


func open(skills: Array[StringName], positions: Array[Vector2], hero_at := Vector2.ZERO) -> void:
	var diag := ValidationResult.new()
	assert(host.start(1, diag, 7, &"char_1", true))
	var actions: Array[ActionDef] = [_plain(&"strike", ActionDef.NORMAL, &"sword")]
	for id: StringName in skills:
		actions.append(action(id))
	hero = _register(Combatant.Team.PLAYER, hero_at, actions, &"base")
	for position: Vector2 in positions:
		foes.append(_register(Combatant.Team.ENEMY, position,
			[_plain(&"claw", ActionDef.NORMAL, &"claw")], &"grunt"))
	assert(host.register_class_actions(hero, &"rank_1", skills,
		V101SkillCatalog.find(&"warrior_whirl").resource_id, RAGE, RAGE, 0, 30))
	arena.render(host.snapshot())
	projection.prime(host.snapshot())


func _register(team: Combatant.Team, position: Vector2, actions: Array[ActionDef],
		definition_id: StringName) -> ActorRef:
	var base := StatBlock.create(HERO_HP, 132, 0)
	base.attack_speed = 10000
	base.cast_speed = 10000
	base.projectile_speed = 10000
	base.move_speed = 600.0
	var spawn := ActorSpawn.new()
	spawn.profile = ClassStatProfile.create(&"fixture", &"w3", base, StatBlock.new())
	spawn.definition_id = definition_id
	spawn.character_id = &"char_1" if team == Combatant.Team.PLAYER else &""
	spawn.team = team
	spawn.position = position
	spawn.action_definitions = actions
	spawn.normal_action_id = actions[0].action_id
	var diag := ValidationResult.new()
	if team == Combatant.Team.PLAYER:
		var allocation := AttributeAllocation.restore(8, &"base", AttributeAllocation.earned_for(8, &"base"),
			{&"str": 0, &"agi": 0, &"vit": 0, &"int": 0}, AttributeAllocation.earned_for(8, &"base"), diag)
		spawn.effective_primary = V101W2BaseWeaponContent.resolve_equipped_passive(
			&"sword", allocation, diag).primary_snapshot()
	var actor := host.register_actor(spawn, diag)
	assert(diag.is_valid(), diag.summary())
	return actor


func submit(skill_id: StringName, target: ActorRef) -> void:
	_intent += 1
	var rejected := host.submit_attack(AttackIntent.create(_intent, hero, target, skill_id))
	assert(rejected == &"", String(rejected))


## One simulation tick; returns the rows the arena was given.
func step() -> Array[Dictionary]:
	var result := host.step()
	var snapshot := host.snapshot()
	arena.render(snapshot)
	var out := projection.prepare(result, false, snapshot)
	arena.apply_typed_combat_events(out)
	rows.append_array(out)
	return out


## Steps until a tick publishes a row of `type`; returns that row, or {} after `limit` ticks.
func step_until(type: StringName, limit: int = 90) -> Dictionary:
	for i: int in limit:
		for row: Dictionary in step():
			if row["type"] == type:
				return row
	return {}


func close() -> void:
	host.stop()
