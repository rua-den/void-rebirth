class_name Combatant
extends RefCounted
## Authoritative per-actor simulation state owned by the host (D15-d: the host is the sole
## position authority). HP and stats stay inside ActorCombatState (F02). Pure data, no engine.

enum Team { PLAYER, ENEMY }

var state: ActorCombatState
var team: Team = Team.ENEMY
var definition_id: StringName = &""
var character_id: StringName = ActorSnapshot.NO_CHARACTER
var position: Vector2 = Vector2.ZERO
var radius: float = 0.0
var move_speed: float = 0.0
var attack_range: float = 0.0
var attack_interval_ticks: int = 1
## Starts 0 on spawn (D15-c).
var cooldown_ticks: int = 0
## Sticky target (D15-e); ActorRef.none() means no target.
var target: ActorRef = ActorRef.none()


func actor() -> ActorRef:
	return state.actor()


func actor_id() -> int:
	return state.actor().actor_id


func is_alive() -> bool:
	return state.is_alive()


## V1 radius-inclusive / W1 typed center-distance rule. Movement uses this stop distance.
func reach_against(other: Combatant) -> float:
	return TargetSelector.effective_reach(attack_range, other.radius, state.uses_typed_stats())


func in_reach_of(other: Combatant) -> bool:
	return TargetSelector.within_reach(position, other.position, reach_against(other))
