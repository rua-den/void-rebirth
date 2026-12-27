class_name MageController
extends IntentSource
## F06 Mage idle controller (D15-f, D12). Holds center, never pursues or kites, attacks the
## nearest living enemy inside reach (single target, no AoE). Stateless apart from its fixed
## inputs: it reads the start-of-tick snapshot, has no clock, and is order-independent.
##
## Recovery (D15-f): if |pos - center| > center_tolerance it emits a Move toward the center with
## stop_distance = center_tolerance, i.e. it returns to the tolerance boundary and then stops
## (stateless, no hysteresis; chosen because D15-f says "within tolerance it does not move").
## Intent sequences derive from the tick (move 2t+1, attack 2t+2) so they strictly increase per
## actor within a generation, and a restarted host (tick 0, cleared sequences) stays valid.

var _actor: ActorRef = ActorRef.none()
var _center: Vector2 = Vector2.ZERO
var _tolerance: float = 30.0


## Null (with diagnostics) when the actor/center/content is invalid.
static func create(
	actor_ref: ActorRef,
	center: Vector2,
	content: MageClassContent = null,
	diagnostics: ValidationResult = null
) -> MageController:
	var used: MageClassContent = content if content != null else MageClassContent.fixture()
	var check: ValidationResult = used.validate()
	if actor_ref == null or actor_ref.is_none():
		check.add(ValidationResult.CODE_NULL_VALUE, "mage_controller", "actor_ref", "Actor ref is required.")
	if not center.is_finite():
		check.add(ValidationResult.CODE_NOT_FINITE, "mage_controller", "center", "Center must be finite.")
	if not check.is_valid():
		if diagnostics != null:
			diagnostics.merge(check)
		return null
	var controller := MageController.new()
	controller._actor = actor_ref.duplicate_ref()
	controller._center = center
	controller._tolerance = used.center_tolerance
	return controller


func produce(query: ControllerTargetQuery, snapshot: SimulationSnapshot) -> IntentBatch:
	var batch := IntentBatch.new()
	var self_view: CombatantSnapshot = snapshot.find(_actor)
	# D02: a dead (removed) or 0-HP player issues no intents.
	if self_view == null or self_view.actor.hp <= 0:
		return batch
	var tick_base: int = snapshot.tick * 2
	var position: Vector2 = self_view.actor.position
	var target: ActorRef = query.acquire_target(_actor, TargetPolicy.reach())
	var target_view := snapshot.find(target)
	if target_view != null and EnemyArchetypeContent.is_rift(target_view.actor.definition_id):
		if not TargetSelector.within_reach(position, target_view.actor.position, self_view.attack_range):
			batch.moves.append(MoveIntent.toward_target(tick_base + 1, _actor, target))
			return batch
	elif position.distance_to(_center) > _tolerance + CombatConstants.EPS:
		batch.moves.append(MoveIntent.toward_point(tick_base + 1, _actor, _center, _tolerance))
	if not target.is_none() and self_view.cooldown_ticks == 0:
		batch.attacks.append(AttackIntent.create(tick_base + 2, _actor, target))
	return batch
