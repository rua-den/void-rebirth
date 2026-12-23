extends GutTest
## Shared V101-D46/D47 fixture: the five authored rows and a real typed host. Every attack,
## skill and area below is synthetic; no class content, live composition or save is used.

const CLASS_IDS: Array[StringName] = [&"warrior", &"archer", &"wizard", &"brawler", &"assassin"]
const ROWS := {
	&"warrior": {"resource_id": &"rage", "initial_x100": 0, "regen_x100": 100,
		"gain_hit_dealt_x100": 600, "gain_hit_taken_x100": 400},
	&"archer": {"resource_id": &"focus", "initial_x100": 10000, "regen_x100": 300,
		"gain_hit_dealt_x100": 200, "gain_delivery_kind": &"projectile", "loss_hit_taken_bps": 5000},
	&"wizard": {"resource_id": &"mana", "initial_x100": 10000, "regen_x100": 400,
		"gain_kill_x100": 1000},
	&"brawler": {"resource_id": &"chi", "initial_x100": 0, "regen_x100": 100,
		"gain_combo_x100": 800, "combo_window_ticks": 60, "gain_delivery_kind": &"melee"},
	&"assassin": {"resource_id": &"energy", "initial_x100": 10000, "regen_x100": 500,
		"gain_behind_x100": 1500},
}
const SKILL: StringName = &"fixture_skill"
const SLOW_SKILL: StringName = &"fixture_slow_skill"

var host: SimulationHost
var hero: ActorRef
var _sequence: int = 0


func after_each() -> void:
	if host != null:
		host.stop()
	host = null


func _row(class_id: StringName, overrides: Dictionary = {}) -> Dictionary:
	var row := {"resource_id": &"", "capacity_x100": 10000, "initial_x100": 0, "regen_x100": 0,
		"regen_interval_ticks": 30, "gain_hit_dealt_x100": 0, "gain_hit_taken_x100": 0,
		"gain_kill_x100": 0, "gain_combo_x100": 0, "combo_window_ticks": 0, "gain_behind_x100": 0,
		"loss_hit_taken_bps": 0, "gain_delivery_kind": &""}
	row.merge(ROWS[class_id], true)
	row.merge(overrides, true)
	return row


func _rule(row: Dictionary) -> ClassResourceRule:
	var rule := ClassResourceRule.from_row(row)
	assert_not_null(rule, str(row))
	return rule


func _action(id: StringName, category: StringName = ActionDef.NORMAL,
		delivery: StringName = ActionDef.MELEE) -> ActionDef:
	var def := ActionDef.new()
	def.action_id = id
	def.cooldown_group = id
	def.category = category
	def.delivery_kind = delivery
	def.range_units = 200.0
	def.recovery_ticks = 1
	if category != ActionDef.CLASS_ACTIVE:
		def.origin_family_id = &"sword"
	if delivery == ActionDef.PROJECTILE:
		def.projectile_speed_units_s = 300.0
		def.projectile_collision = ActionDef.FIXED_ENDPOINT
		def.projectile_hit_radius = 8.0
		def.projectile_expiry_ticks = 120
	return def


func _area(id: StringName, centered_on_caster: bool) -> ActionDef:
	var def := _action(id, ActionDef.WEAPON_ACTIVE, ActionDef.INSTANT)
	def.windup_ticks = TelegraphedImpact.MIN_WARNING_TICKS
	def.area_shape = ImpactShape.circle(Vector2.ZERO, 100.0)
	def.area_center_source = centered_on_caster
	def.area_max_targets = 8
	return def


func _hero_actions(resource_id: StringName, cost: int) -> Array[ActionDef]:
	var flurry := _action(&"flurry", ActionDef.WEAPON_ACTIVE)
	flurry.impact_offsets = [0, 5]
	flurry.recovery_ticks = 6
	flurry.cancel_windows = [Vector2i(2, 3)]
	flurry.cancel_successors = [ActionDef.NO_SUCCESSOR]
	var field := _area(&"field", false)
	field.area_zone_duration_ticks = 30
	field.area_zone_pulse_interval_ticks = 10
	var skill := _action(SKILL, ActionDef.CLASS_ACTIVE)
	skill.resource_id = resource_id
	skill.resource_cost = cost
	var slow := skill.duplicate_def()
	slow.action_id = SLOW_SKILL
	slow.cooldown_group = SLOW_SKILL
	slow.windup_ticks = 12
	slow.recovery_ticks = 18
	slow.cooldown_ticks = 60
	slow.cancel_windows = [Vector2i(5, 6)]
	slow.cancel_successors = [ActionDef.NO_SUCCESSOR]
	return [_action(&"strike"), _action(&"shot", ActionDef.NORMAL, ActionDef.PROJECTILE), flurry,
		_area(&"wave", true), field, skill, slow]


func _spawn(team: Combatant.Team, position: Vector2, hp: int, actions: Array[ActionDef]) -> ActorRef:
	var base := StatBlock.create(hp, 100, 0)
	base.magic_atk = 100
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


func _foe(position: Vector2, hp: int = 1000) -> ActorRef:
	var claw := _action(&"claw")
	claw.origin_family_id = &"claw"
	return _spawn(Combatant.Team.ENEMY, position, hp, [claw])


func _start_host() -> void:
	after_each()
	_sequence = 0
	host = SimulationHost.new()
	assert_true(host.start(1, ValidationResult.new(), 7, &"char_1", true))


## Registers the row's pool with its rule; `with_rule` false keeps the pre-W3 call shape.
func _register(row: Dictionary, with_rule: bool = true) -> bool:
	var ids: Array[StringName] = [SKILL, SLOW_SKILL]
	if not with_rule:
		return host.register_class_actions(hero, &"rank_1", ids, row.resource_id, row.capacity_x100,
			row.initial_x100, row.regen_x100, row.regen_interval_ticks)
	return host.register_class_actions(hero, &"rank_1", ids, row.resource_id, row.capacity_x100,
		row.initial_x100, row.regen_x100, row.regen_interval_ticks, _rule(row))


## A hero with a registered pool and one enemy per position, ids in position order.
func _open(row: Dictionary, positions: Array = [Vector2(30, 0)], foe_hp: int = 1000,
		cost: int = 3000, with_rule: bool = true) -> Array[ActorRef]:
	_start_host()
	hero = _spawn(Combatant.Team.PLAYER, Vector2.ZERO, 1000, _hero_actions(row.resource_id, cost))
	var foes: Array[ActorRef] = []
	for position: Vector2 in positions:
		foes.append(_foe(position, foe_hp))
	assert_true(_register(row, with_rule))
	return foes


func _submit(source: ActorRef, target: ActorRef, id: StringName) -> void:
	_sequence += 1
	assert_eq(host.submit_attack(AttackIntent.create(_sequence, source, target, id)), &"", String(id))


## Submits one hero action and runs that tick; a zero-windup action lands inside it.
func _use(id: StringName, target: ActorRef) -> StepResult:
	_submit(hero, target, id)
	return host.step()


func _struck_by(foe: ActorRef) -> StepResult:
	_submit(foe, hero, &"claw")
	return host.step()


func _idle(ticks: int) -> void:
	for i: int in ticks:
		host.step()


func _amount() -> int:
	return host.class_resource_amount(hero)


func _hits(result: StepResult) -> int:
	return result.events.filter(func(event: SimEvent) -> bool: return event.type == SimEvent.ATTACK_HIT).size()


func _rejected(result: StepResult, code: StringName) -> bool:
	for rejection: IntentRejection in result.rejections:
		if rejection.diagnostics != null and rejection.diagnostics.has_code(code):
			return true
	return false
