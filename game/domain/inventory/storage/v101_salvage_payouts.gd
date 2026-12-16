extends RefCounted
## Payout policy only. An entry does not enable that quality in item templates or loot.
## Each pair is (Gold, Cogs) in whole units.
const BY_QUALITY: Dictionary = {
	&"bronze": Vector2i(1, 1),
	&"silver": Vector2i(2, 2),
	&"gold": Vector2i(3, 3),
}


static func for_quality(quality: StringName) -> Vector2i:
	return BY_QUALITY.get(quality, Vector2i.ZERO)
