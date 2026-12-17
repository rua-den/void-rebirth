class_name DamageFormula
extends RefCounted
## D15-b / C07 shared arithmetic. V1 uses neutral coefficient; W1 typed
## callers validate bounded attack/defense/coefficient before resolution.

## Shared multiplicative integer rounding, before the target's own defense.
@warning_ignore("integer_division")
static func pre_defense(attack: int, coefficient_bps: int) -> int:
	return attack if coefficient_bps == StatRegistry.BPS else attack * coefficient_bps / StatRegistry.BPS


static func compute(attack: int, defense: int, coefficient_bps: int = StatRegistry.BPS) -> int:
	# Neutral path preserves legacy arithmetic without even a scaling call.
	var scaled := attack if coefficient_bps == StatRegistry.BPS else pre_defense(attack, coefficient_bps)
	return maxi(1, scaled - defense)
