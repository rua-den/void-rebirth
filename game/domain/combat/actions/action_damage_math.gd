class_name ActionDamageMath
extends RefCounted
## Bounded, integer-only pre-defense preparation; never owns HP, cooldown or
## effective-primary publication. Integer fixture calls preserve the existing
## oracle; admitted actions use the actor owner's detached fixed-point value.

const INVALID_TOTAL: int = -1


static func capture_total(definition: ActionDef, snapshot: StatBlock,
		effective_primary_id: StringName = &"", effective_primary_value: int = -1) -> int:
	if definition == null:
		return INVALID_TOTAL
	var q := 0
	if definition.supplemental_attribute_id != &"":
		if (effective_primary_id != definition.supplemental_attribute_id or effective_primary_value < 0
				or effective_primary_value > StatRegistry.MAX_VALUE):
			return INVALID_TOTAL
		q = effective_primary_value * EffectivePrimarySnapshot.SCALE
	elif effective_primary_id != &"" or effective_primary_value != -1:
		return INVALID_TOTAL
	return _capture_fixed_total(definition, snapshot, q)


static func capture_authoritative_total(definition: ActionDef, snapshot: StatBlock,
		effective_primary: EffectivePrimarySnapshot) -> int:
	if definition == null:
		return INVALID_TOTAL
	if definition.supplemental_attribute_id == &"":
		return capture_total(definition, snapshot) if effective_primary == null else INVALID_TOTAL
	if (effective_primary == null or effective_primary.family_id() != definition.origin_family_id
			or not effective_primary.validate().is_valid()):
		return INVALID_TOTAL
	return _capture_fixed_total(definition, snapshot, effective_primary.value_q(definition.supplemental_attribute_id))


@warning_ignore("integer_division")
static func _capture_fixed_total(definition: ActionDef, snapshot: StatBlock, q: int) -> int:
	if (snapshot == null or not definition.uses_pre_defense_math() or not definition.validate().is_valid()
			or q < 0 or q > EffectivePrimarySnapshot.MAX_Q):
		return INVALID_TOTAL
	var attack := snapshot.magic_atk if definition.damage_channel == DamageRequest.MAGIC else snapshot.physical_atk
	if attack < 0 or attack > StatRegistry.MAX_VALUE:
		return INVALID_TOTAL
	# All operands are bounded before multiplication; the sum is at most 2e16.
	var numerator := attack * definition.coefficient_bps * EffectivePrimarySnapshot.SCALE
	numerator += q * definition.supplemental_coefficient_bps
	return numerator / (StatRegistry.BPS * EffectivePrimarySnapshot.SCALE)


@warning_ignore("integer_division")
static func impact_share(total: int, count: int, index: int) -> int:
	if (total < 0 or total > DamageRequest.MAX_PRE_DEFENSE_AMOUNT
			or count < 1 or count > ActionDef.MAX_IMPACTS or index < 0 or index >= count):
		return INVALID_TOTAL
	return total / count + (1 if index < total % count else 0)
