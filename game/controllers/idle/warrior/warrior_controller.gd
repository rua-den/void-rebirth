class_name WarriorController
extends IntentSource
## F05 Warrior idle controller (D15-e, D12). Bound to one actor reference (generation + id), so
## a stop()/start() of the host leaves a stale controller that emits nothing; build a new one
## per generation. It reads the start-of-tick snapshot, selects a target through the host
## (sticky, nearest, lowest id, leash = patrol_radius + leash_margin) and emits Move/Attack
## intents. It holds no clock and no RNG and never mutates the simulation.
##
## States (derived each tick, not stored): attack (target in predicted reach and cooldown 0),
## approach (target eligible), search/retarget (target dead or ineligible: the host picks the next
## one in the same phase 1, no forced center return) and return-home (no eligible target: move
## toward center, stop within home_idle_radius, never attack). Patrol is bounded by the
## position clamp |pos| <= patrol_radius; the controller needs no random wandering.
##
## The F03 clamp disc is centered on the arena origin, so `center` must be Vector2.ZERO.

var _actor: ActorRef
var _center: Vector2
var _params: WarriorControllerParams
var _next_sequence: int = 1


## Returns null (with diagnostics when given) for an unusable actor, center or parameters.
## `params` null uses the D08/D15-e fixture values; the controller keeps its own copy.
static func create(
	actor: ActorRef,
	center: Vector2 = Vector2.ZERO,
	params: WarriorControllerParams = null,
	diagnostics: ValidationResult = null
) -> WarriorController:
	var sink: ValidationResult = diagnostics if diagnostics != null else ValidationResult.new()
	var resolved: WarriorControllerParams = WarriorControllerParams.fixture() if params == null else params
	var problems: ValidationResult = resolved.validate()
	sink.merge(problems)
	if actor == null or actor.is_none():
		sink.add(ValidationResult.CODE_NULL_VALUE, "warrior_controller", "actor", "Actor reference required.")
	if center != Vector2.ZERO:
		sink.add(
			ValidationResult.CODE_OUT_OF_RANGE,
			"warrior_controller",
			"center",
			"The F03 patrol clamp is origin-centered; center must be (0, 0)."
		)
	if not problems.is_valid() or actor == null or actor.is_none() or center != Vector2.ZERO:
		return null
	var controller := WarriorController.new()
	controller._actor = actor.duplicate_ref()
	controller._center = center
	controller._params = resolved.duplicate_params()
	return controller


func actor() -> ActorRef:
	return _actor.duplicate_ref()


func produce(host: SimulationHost, snapshot: SimulationSnapshot) -> IntentBatch:
	var batch := IntentBatch.new()
	if host == null or snapshot == null or not snapshot.running or snapshot.generation != _actor.generation:
		return batch
	var me: CombatantSnapshot = snapshot.find(_actor)
	if me == null or me.actor.hp <= 0:
		return batch  # D02: a dead player issues no intents
	var target_ref: ActorRef = host.acquire_target(_actor, TargetPolicy.leash(_center, _params.leash_limit()))
	var target: CombatantSnapshot = null if target_ref.is_none() else snapshot.find(target_ref)
	if target == null:
		_return_home(batch, me)
		return batch
	var start: Vector2 = me.actor.position
	var reach: float = me.attack_range + target.radius
	var moved: Vector2 = MovementRules.clamp_to_disc(
		MovementRules.step_toward(start, target.actor.position, me.actor.move_speed_units_per_second, reach),
		_params.patrol_radius
	)
	if moved != start:
		batch.moves.append(MoveIntent.toward_target(_take_sequence(), _actor, target_ref, _params.patrol_radius))
	# The attack is only emitted when it can be valid after this tick's move; F03 still
	# revalidates liveness, reach and cooldown at resolution.
	if me.cooldown_ticks == 0 and moved.distance_to(target.actor.position) <= reach + CombatConstants.EPS:
		batch.attacks.append(AttackIntent.create(_take_sequence(), _actor, target_ref))
	return batch


func _return_home(batch: IntentBatch, me: CombatantSnapshot) -> void:
	var distance: float = me.actor.position.distance_to(_center)
	if distance > _params.home_idle_radius + CombatConstants.EPS:
		batch.moves.append(
			MoveIntent.toward_point(
				_take_sequence(), _actor, _center, _params.home_idle_radius, _params.patrol_radius
			)
		)


func _take_sequence() -> int:
	var sequence: int = _next_sequence
	_next_sequence += 1
	return sequence
