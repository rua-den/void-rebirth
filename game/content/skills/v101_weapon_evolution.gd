class_name V101WeaponEvolution
extends RefCounted
## V101-D99 (D19): weapon active evolution by the mastery of the equipped family. One typed row
## per step, shared by every weapon active. It only rewrites authored ActionDef values on a
## detached copy, so there is no extra damage path; an accepted action keeps the copy it took.


class Row extends RefCounted:
	var mastery_level: int
	var damage_bps: int
	var cooldown_bps: int

	static func make(level: int, damage: int, cooldown: int) -> Row:
		var row := Row.new()
		row.mastery_level = level
		row.damage_bps = damage
		row.cooldown_bps = cooldown
		return row


## Ascending by mastery level. A later row replaces an earlier one; they never stack.
static func rows() -> Array[Row]:
	return [Row.make(40, 11500, StatRegistry.BPS), Row.make(80, 13000, 8500)]


## The highest reached row, or null before the first one.
static func row_for(mastery_level: int) -> Row:
	var reached: Row = null
	for row: Row in rows():
		if mastery_level >= row.mastery_level:
			reached = row
	return reached


@warning_ignore("integer_division")
static func damage_value(bps: int, mastery_level: int) -> int:
	var row := row_for(mastery_level)
	return bps if row == null else bps * row.damage_bps / StatRegistry.BPS


@warning_ignore("integer_division")
static func cooldown_value(ticks: int, mastery_level: int) -> int:
	var row := row_for(mastery_level)
	return ticks if row == null else ticks * row.cooldown_bps / StatRegistry.BPS


## A detached definition for this mastery level. Only weapon actives evolve.
static func evolved(action: ActionDef, mastery_level: int) -> ActionDef:
	var out := action.duplicate_def()
	if out.category != ActionDef.WEAPON_ACTIVE:
		return out
	out.coefficient_bps = damage_value(out.coefficient_bps, mastery_level)
	out.supplemental_coefficient_bps = damage_value(out.supplemental_coefficient_bps, mastery_level)
	for index: int in out.chain_coefficients.size():
		out.chain_coefficients[index] = damage_value(out.chain_coefficients[index], mastery_level)
	out.area_zone_coefficient_bps = damage_value(out.area_zone_coefficient_bps, mastery_level)
	out.cooldown_ticks = cooldown_value(out.cooldown_ticks, mastery_level)
	return out
