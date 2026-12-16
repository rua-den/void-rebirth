class_name DamageFormula
extends RefCounted
## D15-b / C07 shared arithmetic. V1 uses neutral coefficient; W1 typed
## callers validate bounded attack/defense/coefficient before resolution.

@warning_ignore("integer_division")
static func compute(attack: int, defense: int, coefficient_bps: int = StatRegistry.BPS) -> int:
	# Neutral path preserves legacy arithmetic and avoids unnecessary multiplication.
	var scaled: int = attack if coefficient_bps == StatRegistry.BPS else attack * coefficient_bps / StatRegistry.BPS
	return maxi(1, scaled - defense)
