class_name ActionFlight
extends RefCounted
## C06: detached projectile flight and swept geometry, no node, timer or HP writes.
var action: ActionInstance
var arrival_tick: int
var expiry_tick: int
var source_team: Combatant.Team
var spatial_endpoint: Vector2
var travel_ticks_exact: float
var _previous_target_position: Vector2
var _previous_target_tick: int
var _units_per_tick: float
var _guided_previous: Vector2
var _guided_position: Vector2
var _guided_heading: Vector2
var fan_index: int = 0
var _fan_angle: float = 0.0
var fan_contacts: Dictionary = {}
var dealt_damage: bool = false


static func create(release: ActionInstance, shooter_team: Combatant.Team, ordinal: int = 0, contacts: Dictionary = {}) -> ActionFlight:
	var velocity: float = release.definition.projectile_speed_units_s * float(release.source_stats.projectile_speed) / float(StatRegistry.BPS)
	if not is_finite(velocity) or velocity <= 0.0:
		return null
	var distance: float = release.release_origin.distance_to(release.release_target)
	var duration: float = distance / velocity * float(CombatConstants.TICK_RATE)
	var endpoint := release.release_target
	var fan := release.definition.projectile_fan_degrees
	var angle := 0.0 if fan.is_empty() else deg_to_rad(fan[ordinal])
	if release.definition.first_eligible_contact():
		# The in-range actor is an aim reference, never the flight's victim.
		if not release.definition.freeze_projectile_heading and release.definition.projectile_warning_radius == 0.0 and distance <= 0.0:
			return null
		var dir := (release.frozen_heading if release.definition.freeze_projectile_heading
			else release.release_origin.direction_to(release.release_target))
		dir = ActorFacing.normalized_or(dir).rotated(angle)
		var reach := release.definition.projectile_travel_limit_units
		endpoint = release.release_origin + dir * reach
		duration = reach / (velocity / float(CombatConstants.TICK_RATE))
	if not endpoint.is_finite() or not is_finite(duration) or duration > float(ActionScheduler.MAX_TICK):
		return null
	var flight := ActionFlight.new()
	flight.action = release.duplicate_instance()
	flight.action.projectile_fan_index = ordinal
	flight.source_team = shooter_team
	flight.spatial_endpoint = endpoint
	flight.travel_ticks_exact = duration
	flight.arrival_tick = release.release_tick + maxi(1, ceili(duration))
	flight.expiry_tick = release.release_tick + release.definition.projectile_expiry_ticks
	flight._previous_target_position = release.release_target
	flight._previous_target_tick = release.release_tick
	flight._units_per_tick = velocity / float(CombatConstants.TICK_RATE)
	flight._guided_previous = release.release_origin
	flight._guided_position = release.release_origin
	flight._guided_heading = release.release_origin.direction_to(endpoint)
	flight._fan_angle = angle
	flight.fan_index = ordinal
	flight.fan_contacts = contacts
	return flight


func is_guided() -> bool:
	return action.definition.projectile_guidance == ActionDef.TRACK_LOCKED_TARGET


func due_tick() -> int:
	return expiry_tick if is_guided() and not action.definition.first_eligible_contact() else mini(arrival_tick, expiry_tick)


func guided_segment() -> PackedVector2Array:
	return PackedVector2Array([_guided_previous, _guided_position])


func position_at(tick: int) -> Vector2:
	var duration := travel_ticks_exact if action.definition.first_eligible_contact() else float(arrival_tick - action.release_tick)
	var progress := clampf(float(tick - action.release_tick) / duration, 0.0, 1.0)
	# Both contact and presentation consume the same detached straight line.
	return action.release_origin.lerp(spatial_endpoint, progress)

func travel_direction_at(tick: int) -> Vector2:
	var p0 := position_at(tick - 1)
	var p1 := position_at(tick)
	if is_guided():
		p0 = _guided_previous
		p1 = _guided_position
	var segment := p1 - p0
	# Preserve any non-zero detached trajectory, including sub-EPS fixed-step
	# segments. EPS is for range comparisons, not for projectile heading.
	if segment.is_finite() and segment.length_squared() > 0.0:
		return segment.normalized()
	return action.release_origin.direction_to(spatial_endpoint)


func step_first_contact_guide(tick: int, target: Vector2, span: float) -> void:
	_guided_previous = _guided_position
	if tick - action.release_tick <= action.definition.projectile_guidance_ticks and target.is_finite():
		var direction := _guided_position.direction_to(target)
		if direction != Vector2.ZERO:
			_guided_heading = direction.rotated(_fan_angle)
	_guided_position += _guided_heading * _units_per_tick * span


## First-body flights can end partway through their final fixed interval.
func first_contact_step_span(tick: int) -> float:
	return clampf(travel_ticks_exact - float(tick - action.release_tick - 1), 0.0, 1.0)


## Returns the selected target's center at the earliest simultaneous contact
## within this fixed tick, or INF. Flight guidance and contact are separate:
## a guided step follows the same live target, never changes lifetime or speed.
func step_selected_target(tick: int, target_position: Vector2) -> Vector2:
	if tick <= action.release_tick or tick > due_tick():
		return Vector2.INF
	var p0: Vector2
	var p1: Vector2
	if is_guided():
		p0 = _guided_position
		var guide_ticks := action.definition.projectile_guidance_ticks
		if guide_ticks == 0 or tick - action.release_tick <= guide_ticks:
			p1 = p0.move_toward(target_position, _units_per_tick)
			if p1 != p0:
				_guided_heading = p0.direction_to(p1)
		else:
			p1 = p0 + _guided_heading * _units_per_tick
		_guided_previous = p0
		_guided_position = p1
	else:
		p0 = position_at(tick - 1)
		p1 = position_at(tick)
	var current := p1 - target_position
	# Without two valid samples, only the current relative point is known.
	var target_before: Vector2 = _previous_target_position if _previous_target_tick == tick - 1 else target_position
	var previous := p0 - target_before if _previous_target_tick == tick - 1 else current
	_previous_target_position = target_position
	_previous_target_tick = tick
	var fraction := first_contact_fraction(previous, current, action.definition.projectile_hit_radius + CombatConstants.EPS)
	return target_before.lerp(target_position, fraction) if fraction >= 0.0 else Vector2.INF


static func first_contact_fraction(previous: Vector2, current: Vector2, radius: float) -> float:
	var radius_sq := radius * radius
	if previous.length_squared() <= radius_sq:
		return 0.0
	var delta := current - previous
	var length_sq := delta.length_squared()
	if length_sq <= 0.0:
		return -1.0
	var line_nearest := -previous.dot(delta) / length_sq
	var interval_nearest := previous + delta * clampf(line_nearest, 0.0, 1.0)
	if interval_nearest.length_squared() > radius_sq:
		return -1.0
	var line_gap_sq := (previous + delta * line_nearest).length_squared()
	return clampf(line_nearest - sqrt(maxf(0.0, radius_sq - line_gap_sq) / length_sq), 0.0, 1.0)
