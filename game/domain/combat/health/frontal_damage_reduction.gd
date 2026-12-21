class_name FrontalDamageReduction
extends RefCounted
## N11 shared modifier. Geometry is evaluated at impact from authoritative victim
## facing; it is never inferred from an archetype or from presentation.

const MIN_ARC_DEGREES := 0.0
const MAX_ARC_DEGREES := 360.0
const ANGLE_EPSILON := 0.000001

static func validate(reduction_bps: int, arc_degrees: float, inclusive: bool) -> ValidationResult:
	var result := ValidationResult.new()
	if reduction_bps < 0 or reduction_bps > StatRegistry.BPS:
		result.add(ValidationResult.CODE_OUT_OF_RANGE, "frontal_reduction", "reduction_bps", "Reduction must be 0..10000 bps.")
	if not is_finite(arc_degrees) or arc_degrees < MIN_ARC_DEGREES or arc_degrees > MAX_ARC_DEGREES:
		result.add(ValidationResult.CODE_OUT_OF_RANGE, "frontal_reduction", "arc_degrees", "Arc must be finite and within 0..360 degrees.")
	return result

static func applies(victim_facing: Vector2, source_position: Vector2, victim_position: Vector2,
		arc_degrees: float, inclusive: bool, incoming_travel_direction: Vector2 = Vector2.ZERO) -> bool:
	if not validate(0, arc_degrees, inclusive).is_valid() or not victim_facing.is_finite():
		return false
	var to_source := source_position - victim_position
	if incoming_travel_direction.is_finite() and incoming_travel_direction.length_squared() > CombatConstants.EPS * CombatConstants.EPS:
		# Projectile direction points source -> victim, so invert it to obtain the
		# actual incoming ray from the victim toward the source.
		to_source = -incoming_travel_direction
	if not to_source.is_finite() or to_source.length_squared() <= CombatConstants.EPS * CombatConstants.EPS:
		return false
	var half_arc := deg_to_rad(arc_degrees) * 0.5
	var angle := absf(ActorFacing.normalized_or(victim_facing).angle_to(to_source.normalized()))
	return angle <= half_arc + ANGLE_EPSILON if inclusive else angle < half_arc - ANGLE_EPSILON

@warning_ignore("integer_division")
static func reduce_after_defense(amount: int, reduction_bps: int, applies_reduction: bool) -> int:
	if amount <= 0 or not applies_reduction or reduction_bps <= 0:
		return amount
	return amount * (StatRegistry.BPS - mini(reduction_bps, StatRegistry.BPS)) / StatRegistry.BPS
