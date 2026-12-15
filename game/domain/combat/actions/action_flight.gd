class_name ActionFlight
extends RefCounted
## C06: detached single-target straight-flight delivery. No node, timer or HP writes.
var action: ActionInstance
var arrival_tick: int
var expiry_tick: int


static func create(release: ActionInstance) -> ActionFlight:
	var velocity: float = release.definition.projectile_speed_units_s * float(release.source_stats.projectile_speed) / float(StatRegistry.BPS)
	if not is_finite(velocity) or velocity <= 0.0:
		return null
	var distance: float = release.release_origin.distance_to(release.release_target)
	var duration: float = distance / velocity * float(CombatConstants.TICK_RATE)
	if not is_finite(duration) or duration > float(ActionScheduler.MAX_TICK):
		return null
	var flight := ActionFlight.new()
	flight.action = release.duplicate_instance()
	flight.arrival_tick = release.release_tick + maxi(1, ceili(duration))
	flight.expiry_tick = release.release_tick + release.definition.projectile_expiry_ticks
	return flight


func due_tick() -> int:
	return mini(arrival_tick, expiry_tick)


func position_at(tick: int) -> Vector2:
	var progress: float = clampf(float(tick - action.release_tick) / float(arrival_tick - action.release_tick), 0.0, 1.0)
	# Render projection can interpolate this value; collision uses the fixed endpoint.
	return action.release_origin.lerp(action.release_target, progress)
