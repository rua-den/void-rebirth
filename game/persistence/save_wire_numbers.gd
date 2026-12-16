class_name SaveWireNumbers
extends RefCounted
## Shared exact JSON number boundary; no gameplay or schema policy.

const MAX_SAFE_INTEGER: int = 9007199254740991


static func is_integer(value: Variant) -> bool:
	return typeof(value) == TYPE_INT or (typeof(value) == TYPE_FLOAT and is_finite(value) and value == roundf(value))


static func is_safe_integer(value: Variant) -> bool:
	return is_integer(value) and abs(float(value)) <= float(MAX_SAFE_INTEGER)


static func normalize(value: Variant) -> Variant:
	if typeof(value) == TYPE_FLOAT and is_safe_integer(value):
		return int(value)
	if value is Array:
		var array: Array = []
		for entry: Variant in value:
			array.append(normalize(entry))
		return array
	if value is Dictionary:
		var dictionary: Dictionary = {}
		for key: Variant in value:
			dictionary[key] = normalize(value[key])
		return dictionary
	return value
