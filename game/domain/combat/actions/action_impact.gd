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
var projectile_contact_point: Vector2 = Vector2.INF
var projectile_travel_direction: Vector2 = Vector2.ZERO
## Tail hit from the same accepted action, never a new release or flight.
var mastery_secondary: bool = false
var damage: DamageResult


static func create(release: ActionInstance, p_tick: int) -> ActionImpact:
	var result := ActionImpact.new()
	result.action = release.duplicate_instance()
	result.tick = p_tick
	return result
