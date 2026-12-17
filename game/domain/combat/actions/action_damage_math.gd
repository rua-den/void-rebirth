class_name ActionDamageMath
extends RefCounted
## Bounded, integer-only pre-defense preparation; never owns HP, cooldown or
## effective-primary publication. Explicit effective-primary arguments are a
## typed test seam until the combat stat owner can publish that snapshot.

const INVALID_TOTAL: int = -1


@warning_ignore("integer_division")
static func capture_total(definition: ActionDef, snapshot: StatBlock,
		effective_primary_id: StringName = &"", effective_primary_value: int = -1) -> int:
	if (definition == null or snapshot == null or not definition.uses_pre_defense_math()
			or not definition.validate().is_valid()):
		return INVALID_TOTAL
	var attack := snapshot.magic_atk if definition.damage_channel == DamageRequest.MAGIC else snapshot.physical_atk
	if attack < 0 or attack > StatRegistry.MAX_VALUE:
		return INVALID_TOTAL
	var numerator := attack * definition.coefficient_bps
	if definition.supplemental_attribute_id != &"":
		if (effective_primary_id != definition.supplemental_attribute_id or effective_primary_value < 0
				or effective_primary_value > StatRegistry.MAX_VALUE):
			return INVALID_TOTAL
		# Each operand is bounded before multiplying: combined numerator <= 2e12.
		numerator += effective_primary_value * definition.supplemental_coefficient_bps
	elif effective_primary_id != &"" or effective_primary_value != -1:
		return INVALID_TOTAL
	return numerator / StatRegistry.BPS


@warning_ignore("integer_division")
static func impact_share(total: int, count: int, index: int) -> int:
	if (total < 0 or total > DamageRequest.MAX_PRE_DEFENSE_AMOUNT
			or count < 1 or count > ActionDef.MAX_IMPACTS or index < 0 or index >= count):
		return INVALID_TOTAL
	return total / count + (1 if index < total % count else 0)
