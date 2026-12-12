class_name DamageFormula
extends RefCounted
## D15-b: damage = max(1, attack - defense), all ints, no crits/misses/variance.


static func compute(attack: int, defense: int) -> int:
	return maxi(1, attack - defense)
