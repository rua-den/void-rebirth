class_name V101EquipmentQualityRoll
extends RefCounted
## Opt-in W2 selection only. The caller supplies one already eligible template
## and its ordered quality pool. No template discovery, affix roll, or drop grant.

const MAX_WEIGHT_TOTAL: int = 2147483647  # Safe upper bound for Godot randi_range.
const ERROR_NO_RNG: StringName = &"no_rng"
const ERROR_INVALID_CHANCE: StringName = &"invalid_chance"
const ERROR_INVALID_TEMPLATE: StringName = &"invalid_template"
const ERROR_INVALID_POOL: StringName = &"invalid_pool"

var error: StringName = &""
var template_id: StringName = &""
var quality_id: StringName = &""
## Outer roll in 1..10,000. Zero means invalid input, not a chance miss.
var drop_roll: int = 0
## Relative weight roll, zero unless the chance passed. Godot resolves a
## singleton bound without advancing the underlying stream.
var quality_roll: int = 0


func dropped() -> bool:
	return quality_id != &""


static func roll(template: V101ItemTemplate, drop_chance_bps: int, quality_ids: Array,
		weights: Array, rng: RandomNumberGenerator) -> V101EquipmentQualityRoll:
	var result := V101EquipmentQualityRoll.new()
	# Fail closed before touching the caller's RNG, even at 0% chance.
	if rng == null:
		result.error = ERROR_NO_RNG
	elif drop_chance_bps < 0 or drop_chance_bps > StatRegistry.BPS:
		result.error = ERROR_INVALID_CHANCE
	elif template == null or not template.validate().is_valid():
		result.error = ERROR_INVALID_TEMPLATE
	else:
		var total := _validated_total(template, quality_ids, weights)
		if total == 0:
			result.error = ERROR_INVALID_POOL
		else:
			result.drop_roll = rng.randi_range(1, StatRegistry.BPS)
			if result.drop_roll <= drop_chance_bps:
				result.quality_roll = rng.randi_range(1, total)
				result.quality_id = LootRoller.id_for_weight_roll(quality_ids, weights, result.quality_roll)
				result.template_id = template.template_id
	return result


static func _validated_total(template: V101ItemTemplate, quality_ids: Array, weights: Array) -> int:
	if quality_ids.is_empty() or quality_ids.size() != weights.size():
		return 0
	var seen: Dictionary = {}
	var total := 0
	for i: int in quality_ids.size():
		var key: Variant = quality_ids[i]
		var weight: Variant = weights[i]
		if (typeof(key) != TYPE_STRING_NAME or not template.allowed_quality_ids.has(key) or seen.has(key)
				or typeof(weight) != TYPE_INT or weight <= 0 or weight > MAX_WEIGHT_TOTAL - total):
			return 0
		seen[key] = true
		total += int(weight)
	return total
