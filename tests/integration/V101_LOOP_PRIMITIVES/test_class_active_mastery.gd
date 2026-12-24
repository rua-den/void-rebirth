extends GutTest
## V101-D64 rule 1 and D47: a class-active kill carries the equipped family's lethal origin and
## gives the kill resource but no hit-dealt resource. Authored Base sword actions, one synthetic
## class action and explicit combat stats; no profile or save.

const HERO: StringName = &"char_1"
const BASH: StringName = &"bash"

var host: SimulationHost
var hero: ActorRef
var _proofs: Dictionary = {}


func after_each() -> void:
	if host != null:
		host.stop()
	host = null


func _bash(family: StringName = &"sword") -> ActionDef:
	var def := ActionDef.new()
	def.action_id = BASH
	def.cooldown_group = BASH
	def.category = ActionDef.CLASS_ACTIVE
	def.origin_family_id = family
	def.range_units = 100.0
	def.recovery_ticks = 1
	def.resource_id = &"rage"
	def.resource_cost = 3000
	return def


func _open(skill: ActionDef) -> void:
	var diag := ValidationResult.new()
	host = SimulationHost.new()
	assert_true(host.start(5, diag, 41, HERO, true), diag.summary())
	var allocation := AttributeAllocation.restore(8, &"base", AttributeAllocation.earned_for(8, &"base"),
		{&"str": 0, &"agi": 0, &"vit": 0, &"int": 0}, AttributeAllocation.earned_for(8, &"base"), diag)
	var spawn := ActorSpawn.new()
	spawn.profile = V101W1BattleContent.base_profile()
	spawn.level = 8
	spawn.team = Combatant.Team.PLAYER
	spawn.definition_id = &"base"
	spawn.character_id = HERO
	spawn.action_definitions = V101W2PlaytestPolicy.actions_for_family(&"sword", diag)
	spawn.normal_action_id = spawn.action_definitions[0].action_id
	spawn.action_definitions.append(skill)
	spawn.effective_primary = V101W2BaseWeaponContent.resolve_equipped_passive(
		&"sword", allocation, diag).primary_snapshot()
	hero = host.register_actor(spawn, diag)
	assert_true(diag.is_valid(), diag.summary())
	var row := {"resource_id": &"rage", "capacity_x100": 10000, "initial_x100": 3000, "regen_x100": 0,
		"regen_interval_ticks": 30, "gain_hit_dealt_x100": 600, "gain_hit_taken_x100": 0,
		"gain_kill_x100": 1000, "gain_combo_x100": 0, "combo_window_ticks": 0, "gain_behind_x100": 0,
		"loss_hit_taken_bps": 0, "gain_delivery_kind": &""}
	var ids: Array[StringName] = [BASH]
	assert_true(host.register_class_actions(hero, &"rank_1", ids, &"rage", 10000, 3000, 0, 30,
		ClassResourceRule.from_row(row)))
	_proofs = {}
	host.stepped.connect(func(result: StepResult) -> void:
		_proofs.merge(host._take_w2_lethal_origins(result)))


func _enemy(hp: int) -> ActorRef:
	var spawn := V101W1BattleContent.enemy_spawn(&"grunt", Vector2(30, 0), 1)
	spawn.position = Vector2(30, 0)
	spawn.profile.base.max_hp = hp
	spawn.profile.base.physical_def = 0
	var diag := ValidationResult.new()
	var actor := host.register_actor(spawn, diag)
	assert_true(diag.is_valid(), diag.summary())
	return actor


func _cast(foe: ActorRef) -> StepResult:
	assert_eq(host.submit_attack(AttackIntent.create(1, hero, foe, BASH)), &"")
	return host.step()


func test_a_class_active_kill_is_attributed_to_the_equipped_family() -> void:
	_open(_bash())
	var foe := _enemy(1)
	_cast(foe)
	assert_true(_proofs.has(foe.actor_id))
	var values: Dictionary = (_proofs[foe.actor_id] as W2LethalOriginStep).values()
	assert_eq([values.family_id, values.action_id, values.action_category],
		[&"sword", BASH, ActionDef.CLASS_ACTIVE])
	assert_eq(host.class_resource_amount(hero), 1000, "kill gain only")


func test_a_surviving_victim_of_a_class_active_gives_no_hit_resource_and_no_origin() -> void:
	_open(_bash())
	var foe := _enemy(5000)
	_cast(foe)
	assert_lt(host.actor_state(foe).hp(), 5000)
	assert_true(_proofs.is_empty())
	assert_eq(host.class_resource_amount(hero), 0)


func test_a_class_active_without_a_family_has_no_mastery_origin() -> void:
	_open(_bash(&""))
	var foe := _enemy(1)
	_cast(foe)
	assert_true(_proofs.is_empty())
