extends RefCounted
## A real typed host drives a real ArenaView with the trial Gloves equipped, in the order the
## live game delivers them. The class actions are test-local ActionDefs with the V101-D71
## shapes; no skill row is read. Actors, positions and stats are synthetic mockup values.

const LiveRig = preload("res://game/presentation/characters/live/live_player_rig.gd")
const Looks = preload("res://game/presentation/characters/gear/v101_w2_weapon_visuals.gd")

const FOE_HP: int = 100000
const CHI: int = 10000
const TWO: StringName = &"synthetic_two"
const THREE: StringName = &"synthetic_three"
const TWELVE: StringName = &"synthetic_twelve"
const SELF_CAST: StringName = &"synthetic_self"
## id -> [impacts, end, cone reach, max targets]
const SHAPES: Dictionary = {
	TWO: [[10, 20], 34, 40.0, 1],
	THREE: [[8, 14, 20], 32, 50.0, 4],
	TWELVE: [[6, 12, 18, 24, 30, 36, 42, 48, 54, 60, 66, 72], 84, 35.0, 1],
	SELF_CAST: [[6], 18, 0.0, 0],
}

var host := SimulationHost.new()
var arena := ArenaView.new()
var projection := CombatVisualProjection.new()
var hero: ActorRef
var foes: Array[ActorRef] = []
var rig: LiveRig
var _intent: int = 0


func _init(parent: Node) -> void:
	parent.add_child(arena)
	arena.set_typed_player_family(&"gloves")
	arena.set_player_equipment({"weapon": {"template_id": String(Looks.trial_template_id(&"gloves")),
		"weapon_family": "gloves", "slot_id": "weapon"}})


static func action(id: StringName) -> ActionDef:
	var row: Array = SHAPES[id]
	var def := ActionDef.new()
	def.action_id = id
	def.cooldown_group = id
	def.category = ActionDef.CLASS_ACTIVE
	def.origin_family_id = &"gloves"
	def.resource_id = &"chi"
	def.resource_cost = 1000
	def.windup_ticks = row[0][0]
	def.recovery_ticks = int(row[1]) - def.windup_ticks
	if row[0].size() > 1:
		def.impact_offsets.assign(row[0])
	if id == SELF_CAST:
		def.delivery_kind = ActionDef.SELF
		def.coefficient_bps = 0
		def.statuses = [StatusDef.create(StatusDef.HASTE, 2500, 360)]
		return def
	def.delivery_kind = ActionDef.INSTANT
	def.coefficient_bps = 3000
	def.area_shape = ImpactShape.cone(Vector2.ZERO, Vector2.RIGHT, row[2], 90.0)
	def.area_center_source = true
	def.area_max_targets = row[3]
	def.range_units = def.area_reach_units()
	return def


func open(ids: Array[StringName], positions: Array[Vector2], attack_speed := 10000,
		foe_hp := FOE_HP, follows := false) -> void:
	var diag := ValidationResult.new()
	var policy := V101W2PlaytestPolicy.create_reward_kit(diag)
	var allocation := AttributeAllocation.new()
	assert(allocation.grant_levels(1, 2, AttributeAllocation.BASE))
	assert(allocation.allocate(AttributeAllocation.STR, 5))
	var lift := policy.compile_loadout(&"gloves", 2, allocation, [], [], [], diag)
	assert(host.start(1, diag, 7, &"char_1", true))
	var spawn := lift.player_spawn(&"char_1", 2, Vector2.ZERO)
	spawn.profile.base.attack_speed = attack_speed
	for id: StringName in ids:
		var def := action(id)
		def.area_follows_caster = follows
		spawn.action_definitions.append(def)
	hero = host.register_actor(spawn, diag)
	assert(diag.is_valid(), diag.summary())
	for position: Vector2 in positions:
		foes.append(_foe(position, foe_hp))
	assert(host.register_class_actions(hero, &"rank_1", ids, &"chi", CHI, CHI, 0, 30))
	arena.render(host.snapshot())
	projection.prime(host.snapshot())
	rig = arena.get_node("PlayerStickmanRig") as LiveRig


func _foe(position: Vector2, hp: int) -> ActorRef:
	var spawn := V101W1BattleContent.enemy_spawn(&"grunt", position, 1)
	spawn.radius = 1.0
	spawn.profile.base.max_hp = hp
	spawn.profile.base.move_speed = 0.0
	var diag := ValidationResult.new()
	var actor := host.register_actor(spawn, diag)
	assert(diag.is_valid(), diag.summary())
	return actor


func submit(id: StringName, target: ActorRef) -> void:
	_intent += 1
	var rejected := host.submit_attack(AttackIntent.create(_intent, hero, target, id))
	assert(rejected == &"", String(rejected))


## One simulation tick; returns the rows the arena was given.
func step() -> Array[Dictionary]:
	var result := host.step()
	var snapshot := host.snapshot()
	arena.render(snapshot)
	var out := projection.prepare(result, false, snapshot)
	arena.apply_typed_combat_events(out)
	return out


## Submits and steps to the accepted START row.
func cast(id: StringName) -> Dictionary:
	submit(id, hero if id == SELF_CAST else foes[0])
	for i: int in 3:
		for row: Dictionary in step():
			if row["type"] == SimEvent.ACTION_STARTED and row["action_def_id"] == id:
				return row
	return {}


func resolved_tick() -> int:
	return host.snapshot().tick - 1


## Forward extension of the punching wrist in the displayed pose.
func reach() -> float:
	var pose := rig.rendered_pose()
	return (pose["r_wrist"] as Vector2).x - (pose["hip"] as Vector2).x


static func row_copy(row: Dictionary, changes: Dictionary) -> Dictionary:
	var out := row.duplicate()
	out.merge(changes, true)
	out.make_read_only()
	return out


func close() -> void:
	host.stop()


## V101-D79: walks the hero one tick toward `point`, then steps and samples like `step`.
func walk_step(point: Vector2) -> Array[Dictionary]:
	_intent += 1
	var rejected := host.submit_move(MoveIntent.toward_point(_intent, hero, point, 0.0))
	assert(rejected == &"", String(rejected))
	return step()


func hero_position() -> Vector2:
	for body: CombatantSnapshot in host.snapshot().actors:
		if body.actor.actor.equals(hero):
			return body.actor.position
	return Vector2.INF
