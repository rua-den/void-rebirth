class_name ActionImpact
extends RefCounted
## Detached outcome of impact index zero. The host projects events and grants
## rewards through existing authorities; neither this value nor a cue grants loot.
var action: ActionInstance
var tick: int
var miss_reason: StringName = &""
var swept_target_center: Vector2 = Vector2.INF
## A first-body hit can resolve against someone other than its launch aim.
var contact_target: ActorRef = null
## A single release can damage many victims but grants hit resource only once.
var repeat_projectile_damage: bool = false
var projectile_continues: bool = false
var projectile_contact_point: Vector2 = Vector2.INF
var projectile_travel_direction: Vector2 = Vector2.ZERO
## Stable distance/actor-id order for shared area batches; -1 preserves legacy ordering.
var area_target_order: int = -1
## Tail hit from the same accepted action, never a new release or flight.
var mastery_secondary: bool = false
var frenzy_fork: bool = false
var zone_pulse: bool = false
var critical: bool = false
var damage: DamageResult


static func create(release: ActionInstance, p_tick: int) -> ActionImpact:
	var result := ActionImpact.new()
	result.action = release.duplicate_instance()
	result.tick = p_tick
	return result
