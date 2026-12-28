class_name SimEvent
extends RefCounted
## Immutable-by-convention simulation event (D11-c/C12). Generation is on the actor refs;
## event_id starts at 1 per generation. For attack_hit: actor = attacker,
## other_actor = target, amount = formula damage (D15-b). For actor_died: actor only.

const ATTACK_HIT: StringName = &"attack_hit"
const ACTOR_DIED: StringName = &"actor_died"
const ACTION_STARTED: StringName = &"action_started"
const ACTION_CANCELLED: StringName = &"action_cancelled"
const AREA_UTILITY_RELEASED: StringName = &"area_utility_released"
const FRIENDLY_HEAL_PULSE: StringName = &"friendly_heal_pulse"
const ALLY_HEALED: StringName = &"ally_healed"
const PROJECTILE_RELEASED: StringName = &"projectile_released"
const ACTION_MISSED: StringName = &"action_missed"

var attempt_id: int = 0
## Character that owned the producing attempt, stamped by the host at start.
var character_id: StringName = &""
var event_id: int = 0
var tick: int = 0
var type: StringName = &""
var actor: ActorRef = ActorRef.none()
var other_actor: ActorRef = ActorRef.none()
var amount: int = 0
var applied_damage: int = 0
## Authoritative HP crossed to zero on this typed impact; not a visual cue.
var killed: bool = false
var critical: bool = false
## actor_died only: where the actor fell. The body is gone before observers run.
var death_position: Vector2 = Vector2.ZERO
## True only for an instantaneous Lv8 follow-up on a different victim. Origin
## fields still identify the accepted primary; this is not a new cast/flight.
var mastery_secondary: bool = false
var rampage_extensions: int = 0
var frenzy_fork: bool = false
var typed: bool = false
var action_sequence: int = 0
## Ordinal of an opt-in multi-impact child; absent on legacy and cast lifecycle rows.
var impact_index: int = -1
var action_def_id: StringName = &""
var origin_family_id: StringName = &""
## ActionDef category of the action.
var action_category: StringName = &""
var delivery_kind: StringName = &""
var start_tick: int = -1
var release_tick: int = -1
var end_tick: int = -1
## Optional detached, speed-resolved anticipation plan. Never applied as a hit.
var planned_impact_ticks: Array[int] = []
var miss_reason: StringName = &""
## Target center at the authoritative swept contact within this simulation tick.
var swept_target_center: Vector2 = Vector2.INF
## Ground-space projectile center at a real first-body contact.
var projectile_continues: bool = false
var projectile_contact_point: Vector2 = Vector2.INF
## Detached values for an admitted flight only; its actual impact remains independent.
var trajectory: Dictionary = {}
## Detached N1/N6 schedule facts published on the accepted start event.
var area_telegraph_identity: StringName = &""
var area_warning_tick: int = -1
var area_impact_tick: int = -1
var area_shape: ImpactShape
## The warning's source is already gone; it lands regardless.
var area_detached: bool = false
var area_max_targets: int = 0
## V101-D79: the area moves with its caster. Set on every action event that carries a telegraph.
var area_follows_caster: bool = false
## Aim of the impact that landed, on the hit events of a following cone or line only.
var area_facing: Vector2 = Vector2.ZERO
var area_pulse_index: int = -1
var area_zone_duration_ticks: int = 0
var area_zone_pulse_interval_ticks: int = 0


static func create(
	p_type: StringName, p_event_id: int, p_tick: int, p_actor: ActorRef, p_other: ActorRef, p_amount: int,
	p_attempt_id: int = -1, p_character_id: StringName = &""
) -> SimEvent:
	var event := SimEvent.new()
	event.type = p_type
	event.attempt_id = p_actor.generation if p_attempt_id < 0 else p_attempt_id
	event.character_id = p_character_id
	event.event_id = p_event_id
	event.tick = p_tick
	event.actor = p_actor.duplicate_ref()
	event.other_actor = p_other.duplicate_ref()
	event.amount = p_amount
	return event
