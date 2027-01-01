class_name V101ItemInstance
extends RefCounted
## C04 durable identity and rolls. Only profile owner allocates IDs and locations.
## No reroll, no owner prefix, no template Resource alias. Factory validates and copies.

const ROLL_SCHEMA_VERSION: int = V101ItemTemplate.ROLL_SCHEMA_V1

var _instance_id: StringName = &""
var _template_id: StringName = &""
var _quality_id: StringName = &""
var _roll_schema_version: int = ROLL_SCHEMA_VERSION
var _main_stats: Array[ItemRolledValue] = []
var enhancement: int = 0
var spent_cogs: int = 0
var locked: bool = false
var _affixes: Array[ItemRolledValue] = []


static func create(id: StringName, template: V101ItemTemplate, quality: StringName,
		schema_version: int, main: Array[ItemRolledValue], affixes: Array[ItemRolledValue],
		diagnostics: ValidationResult, template_validated: bool = false,
		level: int = 0, historical_cogs: int = 0, protective_lock: bool = false) -> V101ItemInstance:
	if template == null or not V101ItemTemplate.valid_id(id) or schema_version != template.roll_schema_version:
		diagnostics.add(ValidationResult.CODE_OUT_OF_RANGE, String(id), "instance", "Invalid ID, template or roll schema.")
		return null
	# `template_validated`: the caller already ran template.validate() on this exact object
	# (a catalog detached by detach_catalog, or earlier in the same decode pass).
	var issues := ValidationResult.new() if template_validated else template.validate()
	if not issues.is_valid() or not template.allowed_quality_ids.has(quality):
		diagnostics.merge(issues)
		diagnostics.add(ValidationResult.CODE_UNKNOWN_KIND, String(id), "quality_id", "Invalid template or unsupported quality.")
		return null
	var required_main: int = 0
	for rule: ItemRollRule in template.main_roll_rules:
		if rule.quality_id == quality:
			required_main += 1
	if main.size() != required_main or affixes.size() != template.required_affix_count(quality):
		diagnostics.add(ValidationResult.CODE_OUT_OF_RANGE, String(id), "rolls", "Wrong main/affix count.")
		return null
	_validate_rows(id, quality, main, template.main_roll_rules, false, issues)
	_validate_rows(id, quality, affixes, template.affix_rules, true, issues)
	if not issues.is_valid():
		diagnostics.merge(issues)
		return null
	var item := V101ItemInstance.new()
	item._instance_id = id
	item._template_id = template.template_id
	item._quality_id = quality
	item._roll_schema_version = schema_version
	if level < 0 or level > item.cap() or historical_cogs != cumulative_cogs(template.tier, level):
		diagnostics.add(ValidationResult.CODE_OUT_OF_RANGE, String(id), "enhancement", "Invalid upgrade history.")
		return null
	item.enhancement = level
	item.spent_cogs = historical_cogs
	item.locked = protective_lock
	item._main_stats = _copy_rows(main)
	item._affixes = _copy_rows(affixes)
	return item


static func _validate_rows(id: StringName, quality: StringName, rows: Array[ItemRolledValue],
		rules: Array[ItemRollRule], affix: bool, issues: ValidationResult) -> void:
	var seen: Dictionary = {}
	for row: ItemRolledValue in rows:
		if row == null:
			issues.add(ValidationResult.CODE_NULL_VALUE, String(id), "rolls", "Null rolled value.")
			continue
		var key: String = String(row.affix_id) if affix else "%s:%s" % [row.stat_id, row.kind]
		if seen.has(key):
			issues.add(ValidationResult.CODE_DUPLICATE_ID, String(id), "rolls", "Repeated roll identity.")
		seen[key] = true
		issues.merge(row.contribution(id).validate("rolls"))
		var matched: bool = false
		for rule: ItemRollRule in rules:
			if rule.matches(quality, row):
				matched = true
				break
		if not matched:
			issues.add(ValidationResult.CODE_OUT_OF_RANGE, String(id), "rolls", "Roll outside authored rules.")


static func _copy_rows(rows: Array[ItemRolledValue]) -> Array[ItemRolledValue]:
	var copy: Array[ItemRolledValue] = []
	for row: ItemRolledValue in rows:
		copy.append(row.duplicate_value())
	return copy


func instance_id() -> StringName:
	return _instance_id


func template_id() -> StringName:
	return _template_id


func quality_id() -> StringName:
	return _quality_id


func roll_schema_version() -> int:
	return _roll_schema_version


func main_stats() -> Array[ItemRolledValue]:
	return _copy_rows(_main_stats)


func affixes() -> Array[ItemRolledValue]:
	return _copy_rows(_affixes)


func cap() -> int:
	return {&"bronze": 5, &"silver": 8, &"gold": 10}.get(_quality_id, 0)


## (Gold, Cogs). Tier IV and V reuse the Tier III factors (V101-D100).
static func price(tier: int, level: int) -> Vector2i:
	if tier < 1 or tier > 5 or level < 1 or level > 10:
		return Vector2i.ZERO
	var step := mini(tier, 3)
	return Vector2i([0, 20, 50, 60][step] * level * level, [0, 12, 36, 84][step] * level)


@warning_ignore("integer_division")
static func cumulative_cogs(tier: int, level: int) -> int:
	return price(tier, level).y * (level + 1) / 2


## Always start from the validated base roll, even after a cold reopen.
func effective_main(at_level: int = enhancement) -> Array[ItemRolledValue]:
	var rows := main_stats()
	for row: ItemRolledValue in rows:
		row.value = floori(row.value * (100 + 4 * at_level) / 100.0)
	return rows


func score() -> int:
	var points := 0
	var hp := 0
	for row: TypedStatContribution in contributions():
		if row.modifier_kind != StatRegistry.FLAT:
			continue
		match row.stat_id:
			StatRegistry.MAX_HP: hp += row.value
			StatRegistry.PHYSICAL_ATK, StatRegistry.MAGIC_ATK, StatRegistry.PHYSICAL_DEF, StatRegistry.MAGIC_DEF:
				points += row.value
	return points + floori(hp / 10.0)


## Profile/equipment caller supplies only eligible equipped items once, in slot order.
## Returned rows detached; same calculator as passive/attribute modifiers.
func contributions() -> Array[TypedStatContribution]:
	var rows: Array[TypedStatContribution] = []
	for row: ItemRolledValue in effective_main():
		rows.append(row.contribution(_instance_id))
	for row: ItemRolledValue in _affixes:
		rows.append(row.contribution(_instance_id))
	return rows
