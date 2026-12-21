class_name W2LethalOriginStep
extends RefCounted
## Detached facts from one landed typed weapon action and the real death it
## caused. This is neither an XP award, a stored entitlement, nor an ActorRef.

var _scope: Dictionary = {}


## Host-only inputs: resolved damage before the body is removed and the exact
## phase-4 death marker. The host never reads these from its public event array.
static func from_resolved_kill(impact: ActionImpact, death: DeathEvent, hit_event_id: int,
		character_id: StringName) -> W2LethalOriginStep:
	if impact == null or impact.action == null or impact.damage == null or death == null 			or death.actor == null or impact.damage.target == null:
		return null
	var action := impact.action
	var damage := impact.damage
	if (not damage.accepted or not damage.killed or damage.applied <= 0 or damage.hp_before <= 0
			or damage.hp_after != 0 or not damage.target.equals(death.actor)
			or action.source == null or action.source.equals(death.actor)
			or action.source.generation != death.actor.generation or character_id == &""
			or action.attempt_id < 1 or impact.tick != death.tick
			or action.sequence < 1 or action.impact_index < 0 or hit_event_id < 1
			or death.event_id <= hit_event_id or action.release_tick < 0 or action.release_tick > impact.tick):
		return null
	var proof := W2LethalOriginStep.new()
	proof._scope = {"character_id": character_id, "generation": action.source.generation,
		"attempt_id": action.attempt_id, "tick": death.tick, "release_tick": action.release_tick,
		"player_actor_id": action.source.actor_id, "victim_actor_id": death.actor.actor_id,
		"family_id": action.definition.origin_family_id, "action_id": action.definition.action_id,
		"action_category": action.definition.category, "action_sequence": action.sequence,
		"impact_index": action.impact_index, "secondary_impact": impact.mastery_secondary,
		"hit_event_id": hit_event_id, "death_event_id": death.event_id}
	proof._scope.make_read_only()
	return proof


func family_id() -> StringName:
	return _scope.get("family_id", &"")


func matches(step: StepResult, player: ActorRef, victim: ActorRef) -> bool:
	return (not _scope.is_empty() and step != null and step.ran and player != null and victim != null
		and step.generation == _scope.generation and step.attempt_id == _scope.attempt_id
		and step.character_id == _scope.character_id and step.tick == _scope.tick
		and player.generation == _scope.generation and victim.generation == _scope.generation
		and player.actor_id == _scope.player_actor_id and victim.actor_id == _scope.victim_actor_id)


## The public copy includes the existing SpawnService identity. It carries
## no actual action, damage object, profile data, or generation authority.
func detached_for_spawn(spawn_id: StringName) -> W2LethalOriginStep:
	if _scope.is_empty() or spawn_id == &"":
		return null
	var proof := W2LethalOriginStep.new()
	proof._scope = _scope.duplicate()
	proof._scope["spawn_id"] = spawn_id
	proof._scope.make_read_only()
	return proof


func values() -> Dictionary:
	return _scope.duplicate()
