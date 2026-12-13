class_name ModifierContribution
extends RefCounted
## Turns one item's authored modifiers (D09) into a single F02 StatContribution. source_id is the
## item instance id, so the same instance can never contribute twice. F02 owns the formula.


static func from_item(item_instance_id: String, template: ItemTemplate) -> StatContribution:
	var flat := StatBlock.new()
	var pct := StatBlock.new()
	for modifier: ItemModifier in template.modifiers:
		var target: StatBlock = flat if modifier.kind == ItemModifier.KIND_FLAT else pct
		match modifier.stat:
			ItemModifier.STAT_MAX_HP:
				target.max_hp += modifier.value
			ItemModifier.STAT_ATTACK:
				target.attack += modifier.value
			ItemModifier.STAT_DEFENSE:
				target.defense += modifier.value
	return StatContribution.create(StringName(item_instance_id), flat, pct)
