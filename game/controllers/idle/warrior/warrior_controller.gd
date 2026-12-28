class_name WarriorController
extends IntentSource
## F05 Warrior idle controller (D15-e, D12). Bound to one actor reference (generation + id), so
## a stop()/start() of the host leaves a stale controller that emits nothing; build a new one
## per generation. It reads the start-of-tick snapshot, selects a target through the host
## (sticky, nearest, lowest id, leash = patrol_radius + leash_margin) and emits Move/Attack
## intents. It holds no clock and no RNG and never mutates the simulation.
##
## States (derived each tick, not stored): attack (cooldown 0 and a target; F03 decides reach at resolution),
## approach (target eligible, move emitted every tick), search/retarget (target dead or ineligible: the host picks the next
## one in the same phase 1, no forced center return) and return-home (no eligible target: move
## toward center, stop within home_idle_radius, never attack). Patrol is bounded by the
## position clamp |pos| <= patrol_radius; the controller needs no random wandering.
##
## One controller per actor per generation: the sequence counter starts at 1 and is never reseeded.
##
## The F03 clamp disc is centered on the arena origin, so `center` must be Vector2.ZERO.

const Tactics = preload("res://game/application/simulation/tactics_phase.gd")
var tactics: Tactics

var _actor: ActorRef
var _center: Vector2
var _params: WarriorControllerParams
## Opt-in for the typed Base Wand only; the fixture Warrior and stock Mage retain their own rules.
var _hold_at_typed_reach: bool = false
var _next_sequence: int = 1


## Returns null (with diagnostics when given) for an unusable actor, center or parameters.
## `params` null uses the D08/D15-e fixture values; the controller keeps its own copy.
static func create(
	actor: ActorRef,
	center: Vector2 = Vector2.ZERO,
	params: WarriorControllerParams = null,
	diagnostics: ValidationResult = null,
	hold_at_typed_reach: bool = false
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
	controller._hold_at_typed_reach = hold_at_typed_reach
	return controller


func actor() -> ActorRef:
	return _actor.duplicate_ref()


## Trusted typed composition updates the policy on the existing source after
## a verified Weapon commit; actor identity and intent sequence stay intact.
func bind_typed_reach_policy(hold_at_reach: bool) -> void:
	_hold_at_typed_reach = hold_at_reach


func produce(query: ControllerTargetQuery, snapshot: SimulationSnapshot) -> IntentBatch:
	var batch := IntentBatch.new()
	if query == null or snapshot == null or not snapshot.running or snapshot.generation != _actor.generation:
		return batch
	var me: CombatantSnapshot = snapshot.find(_actor)
	if me == null or me.actor.hp <= 0:
		return batch  # D02: a dead player issues no intents
	var target_ref: ActorRef = query.acquire_target(_actor, TargetPolicy.leash(_center, _params.leash_limit(), _hold_at_typed_reach))
	var target: CombatantSnapshot = null if target_ref.is_none() else snapshot.find(target_ref)
	if target == null:
		# No eligible target (or a ref the snapshot cannot resolve): fall back to return-home.
		_return_home(batch, me)
		return batch
	var approach := true
	var attack := me.cooldown_ticks == 0
	if _hold_at_typed_reach:
		# The same sticky bounded target is used for pursuit and casting. Typed reach
		# is center-to-center. Outside the pursuit disc a target is eligible
		# only while already in range, so it cannot start a chase.
		var in_reach := TargetSelector.within_reach(me.actor.position, target.actor.position, me.attack_range)
		approach = not in_reach
		attack = attack and in_reach
	if EnemyArchetypeContent.is_rift(target.actor.definition_id):
		# Encounter objectives can be outside the ordinary patrol disc.
		if approach:
			batch.moves.append(MoveIntent.toward_target(_take_sequence(), _actor, target_ref))
	elif tactics != null and tactics.draft.auto and tactics.decision_tick >= 0:
		var move := tactics.movement(snapshot, me, target, _hold_at_typed_reach, _params.patrol_radius)
		if not move.is_empty():
			batch.moves.append(MoveIntent.toward_point(_take_sequence(), _actor, move.point, move.stop, _params.patrol_radius))
	elif approach:
		batch.moves.append(MoveIntent.toward_target(_take_sequence(), _actor, target_ref, _params.patrol_radius))
	if attack:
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
