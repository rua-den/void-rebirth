class_name ItemRolledValue
extends RefCounted
## Detached durable roll. No template reference or RNG. Empty affix_id for main stats.

var affix_id: StringName = &""
var stat_id: StringName = &""
var kind: StringName = &""
var value: int = 0


static func create(affix: StringName, stat: StringName, modifier_kind: StringName,
		amount: int) -> ItemRolledValue:
	var row := ItemRolledValue.new()
	row.affix_id = affix
	row.stat_id = stat
	row.kind = modifier_kind
	row.value = amount
	return row


func duplicate_value() -> ItemRolledValue:
	return ItemRolledValue.create(affix_id, stat_id, kind, value)


func contribution(instance_id: StringName) -> TypedStatContribution:
	return TypedStatContribution.create(instance_id, stat_id, kind, value)
