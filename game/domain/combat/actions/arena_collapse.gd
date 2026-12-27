class_name ArenaCollapse
extends RefCounted
## One source-scoped, advancing arena hazard, evaluated on the host's fixed clock.

const INSET_UNITS: int = 120
const TICKS_PER_UNIT: int = 5
const PULSE_INTERVAL: int = 30
const DAMAGE_MAX_HP_BPS: int = 1000
const INTERACTION_MARGIN: float = 42.0

var action: ActionInstance


func _init(release: ActionInstance) -> void:
	action = release.duplicate_instance()


func pulse_due(tick: int) -> bool:
	var elapsed := tick - action.release_tick
	return elapsed > 0 and elapsed % PULSE_INTERVAL == 0


@warning_ignore("integer_division")
func shape(tick: int) -> ImpactShape:
	var bounds := action.area_telegraph.get_shape().rect_half_extents()
	var inset := mini(INSET_UNITS, maxi(0, tick - action.release_tick) / TICKS_PER_UNIT)
	return ImpactShape.outside_rect((bounds - Vector2.ONE * inset).max(Vector2.ONE))


func future_shape() -> ImpactShape:
	return shape(action.release_tick + INSET_UNITS * TICKS_PER_UNIT)
