class_name CombatantSnapshot
extends RefCounted
## Independent value copy of one actor's simulation state for controllers and presentation.
## Presentation mirrors it and never reads positions back into the simulation (D15-d).

var actor: ActorSnapshot
var team: Combatant.Team = Combatant.Team.ENEMY
var radius: float = 0.0
var summon_due_tick: int = -1
var attack_range: float = 0.0
var attack_interval_ticks: int = 1
var cooldown_ticks: int = 0
var target: ActorRef = ActorRef.none()
var elite_affix: StringName = &""
## Read-only copy of the authoritative heading; presentation shows it and never decides it.
var mark_until := -1
var charge_until := -1
var refund_tick := -1
var blink_tick := -1
var blink_from := Vector2.ZERO
var travel_tick := -1
var travel_from := Vector2.ZERO
var facing: Vector2 = ActorFacing.DEFAULT_HEADING


static func from_combatant(combatant: Combatant) -> CombatantSnapshot:
	var snapshot := CombatantSnapshot.new()
	snapshot.actor = combatant.state.to_snapshot(
		combatant.definition_id, combatant.character_id, combatant.position, combatant.move_speed
	)
	snapshot.team = combatant.team
	snapshot.radius = combatant.radius
	snapshot.summon_due_tick = combatant.summon_due_tick
	snapshot.attack_range = combatant.attack_range
	snapshot.attack_interval_ticks = combatant.attack_interval_ticks
	snapshot.cooldown_ticks = combatant.cooldown_ticks
	snapshot.target = combatant.target.duplicate_ref()
	snapshot.facing = combatant.facing
	snapshot.mark_until = combatant.mark_until
	snapshot.charge_until = combatant.charge_until if combatant.charge_bps > 0 else -1
	snapshot.refund_tick = combatant.refund_tick
	snapshot.blink_tick = combatant.blink_tick
	snapshot.blink_from = combatant.blink_from
	snapshot.travel_tick = combatant.travel_tick
	snapshot.travel_from = combatant.travel_from
	snapshot.elite_affix = combatant.elite_affix
	return snapshot
