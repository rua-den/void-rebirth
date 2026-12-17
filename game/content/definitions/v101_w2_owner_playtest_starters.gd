class_name V101W2OwnerPlaytestStarters
extends RefCounted
## Owner-approved mechanical playtest only. Not a loot table, released
## balance, or alternate W1 catalog. There is no random roll at first launch.

const LEVEL: int = 1
const TIER: int = 1
const MAIN_VALUE: int = 20
const QUALITY: StringName = &"bronze"
const _STATS: Dictionary[StringName, StringName] = {
	&"sword": StatRegistry.PHYSICAL_ATK,
	&"slingshot": StatRegistry.PHYSICAL_ATK,
	&"wand": StatRegistry.MAGIC_ATK,
	&"gloves": StatRegistry.PHYSICAL_ATK,
	&"dagger": StatRegistry.PHYSICAL_ATK,
}


class Starter extends RefCounted:
	var template: V101ItemTemplate
	var roll: ItemRolledValue


static func compile(diag: ValidationResult) -> Array[Starter]:
	var rows: Array[Starter] = []
	if not diag.is_valid():
		return rows
	if _STATS.size() != V101ItemTemplate.TRIAL_FAMILIES.size():
		_problem(diag, "The authored starter table must match all five Base trial families.")
		return rows
	for family: StringName in V101ItemTemplate.TRIAL_FAMILIES:
		var stat: StringName = _STATS.get(family, &"")
		if stat not in [StatRegistry.PHYSICAL_ATK, StatRegistry.MAGIC_ATK]:
			_problem(diag, "Missing or invalid main-stat channel for %s." % family)
			return []
		var rule := ItemRollRule.create(QUALITY, &"", stat, StatRegistry.FLAT, MAIN_VALUE, MAIN_VALUE)
		var template := V101W2TrialWeaponDefinitions.compile_schema2_item(family, [QUALITY], [rule], [], diag)
		if (template == null or template.tier != TIER or template.min_character_level != LEVEL
				or template.roll_schema_version != V101ItemTemplate.ROLL_SCHEMA_V2
				or template.allowed_quality_ids != [QUALITY] or not template.affix_rules.is_empty()):
			if diag.is_valid():
				_problem(diag, "The owner starter contract does not match the compiled template.")
			return []
		var row := Starter.new()
		row.template = template
		row.roll = ItemRolledValue.create(&"", stat, StatRegistry.FLAT, MAIN_VALUE)
		rows.append(row)
	return rows


static func _problem(diag: ValidationResult, message: String) -> void:
	diag.add(ValidationResult.CODE_OUT_OF_RANGE, "w2_owner_playtest_starters", "starter", message)
