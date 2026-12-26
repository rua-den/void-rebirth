class_name V101W2TrialWeaponDefinitions
extends RefCounted
## A01: compile explicit authored profiles for the three new Base trial families.
## No default tuning, catalog registration, spawn, loot, or save writes here.

const FAMILIES: Array[StringName] = [&"slingshot", &"gloves", &"dagger"]
const SCHEMA2_STARTER_ATTACK: int = 20
const _SCHEMA2_STARTER_STATS: Dictionary[StringName, StringName] = {
	&"sword": StatRegistry.PHYSICAL_ATK,
	&"slingshot": StatRegistry.PHYSICAL_ATK,
	&"wand": StatRegistry.MAGIC_ATK,
	&"gloves": StatRegistry.PHYSICAL_ATK,
	&"dagger": StatRegistry.PHYSICAL_ATK,
}
# Stable W1 category lanes. Keeping them preserves ready-at ticks on live swap.
const NORMAL_LANE: StringName = &"w1_base_normal"
const ACTIVE_LANE: StringName = &"w1_base_weapon_active"


## Owned compiled content. Every accessor returns a fresh value.
class Weapon extends RefCounted:
	var _item: V101ItemTemplate
	var _normal: ActionDef
	var _active: ActionDef
	var _passive: TypedStatContribution

	func item_template() -> V101ItemTemplate:
		return _item.duplicate_template()

	func actions() -> Array[ActionDef]:
		return [_normal.duplicate_def(), _active.duplicate_def()]

	func family_passive() -> TypedStatContribution:
		return _passive.duplicate_contribution()


## Historical A01 schema-1 fixture ID. Never reuse it for a schema-2 template.
static func template_id(family: StringName) -> StringName:
	if not FAMILIES.has(family):
		return &""
	return StringName(V101ItemTemplate.W2_TRIAL_TEMPLATE_PREFIX + String(family))


static func schema2_template_id(family: StringName) -> StringName:
	if not V101ItemTemplate.TRIAL_FAMILIES.has(family):
		return &""
	return StringName(V101ItemTemplate.W2_TRIAL_SCHEMA2_TEMPLATE_PREFIX + String(family))


## Canonical schema-2 starter roll, independent of any playtest catalog.
## Return a detached value and never infer the stat for a new/unknown family.
static func schema2_starter_roll(family: StringName) -> ItemRolledValue:
	if schema2_template_id(family) == &"":
		return null
	var stat: StringName = _SCHEMA2_STARTER_STATS.get(family, &"")
	if stat not in [StatRegistry.PHYSICAL_ATK, StatRegistry.MAGIC_ATK]:
		return null
	return ItemRolledValue.create(&"", stat, StatRegistry.FLAT, SCHEMA2_STARTER_ATTACK)


## Explicit W2 fixture/catalog input. No tuned rolls or drop policy are inferred.
static func compile_schema2_item(family: StringName, allowed_quality_ids: Array[StringName],
		main_rules: Array[ItemRollRule], affix_rules: Array[ItemRollRule],
		diagnostics: ValidationResult) -> V101ItemTemplate:
	var id := schema2_template_id(family)
	if diagnostics == null:
		return null
	if id == &"":
		diagnostics.add(ValidationResult.CODE_UNKNOWN_KIND, String(family), "trial_family",
			"Expected one of the five Base trial families.")
		return null
	var item := _item_template(family, id, main_rules, affix_rules)
	item.roll_schema_version = V101ItemTemplate.ROLL_SCHEMA_V2
	item.allowed_quality_ids = allowed_quality_ids
	diagnostics.merge(item.validate())
	return item.duplicate_template() if diagnostics.is_valid() else null


static func normal_id(family: StringName) -> StringName:
	if V101ItemTemplate.RANK_I_WEAPON_FAMILIES.has(family):
		return StringName("w9_%s_normal" % family)
	return StringName("w2_%s_normal" % family) if FAMILIES.has(family) else &""


static func active_id(family: StringName) -> StringName:
	if V101ItemTemplate.RANK_I_WEAPON_FAMILIES.has(family):
		return StringName("w9_%s_active" % family)
	return StringName("w2_%s_active" % family) if FAMILIES.has(family) else &""


static func passive_id(family: StringName) -> StringName:
	if V101ItemTemplate.RANK_I_WEAPON_FAMILIES.has(family):
		return StringName("w9_%s_passive" % family)
	return StringName("w2_%s_passive" % family) if FAMILIES.has(family) else &""


## All behavior/roll inputs are explicit: the shell does not guess range,
## cadence, delivery, speed, strength, or a passive from a family name.
## A malformed authored profile is rejected as a whole, with no fallback.
static func compile(family: StringName, normal: ActionDef, active: ActionDef,
		passive: TypedStatContribution, main_rules: Array[ItemRollRule],
		affix_rules: Array[ItemRollRule], diagnostics: ValidationResult) -> Weapon:
	if diagnostics == null:
		return null
	if not FAMILIES.has(family):
		diagnostics.add(ValidationResult.CODE_UNKNOWN_KIND, String(family), "trial_family",
			"Expected an additional W2 Base trial family.")
		return null

	var item := _item_template(family, template_id(family), main_rules, affix_rules)
	var issues := item.validate()
	_validate_action(normal, family, ActionDef.NORMAL, normal_id(family), NORMAL_LANE, issues)
	_validate_action(active, family, ActionDef.WEAPON_ACTIVE, active_id(family), ACTIVE_LANE, issues)
	if passive == null:
		issues.add(ValidationResult.CODE_NULL_VALUE, String(family), "passive",
			"Exactly one equipped-family passive is required.")
	else:
		issues.merge(passive.validate("passive"))
		if passive.source_id != passive_id(family):
			issues.add(ValidationResult.CODE_UNKNOWN_KIND, String(family), "passive",
				"Passive must belong to the same trial family.")
	if not issues.is_valid():
		diagnostics.merge(issues)
		return null

	var profile := Weapon.new()
	profile._item = item.duplicate_template()
	profile._normal = normal.duplicate_def()
	profile._active = active.duplicate_def()
	profile._passive = passive.duplicate_contribution()
	return profile


static func _item_template(family: StringName, id: StringName,
		main_rules: Array[ItemRollRule], affix_rules: Array[ItemRollRule]) -> V101ItemTemplate:
	var item := V101ItemTemplate.new()
	item.template_id = id
	item.slot_id = &"weapon"
	item.weapon_family_id = family
	var profession: StringName = V101ItemTemplate.FAMILY_CLASSES[family]
	item.class_eligibility = [&"base", profession]
	item.affix_pool_id = StringName("%s_affixes" % item.template_id)
	item.main_roll_rules = main_rules
	item.affix_rules = affix_rules
	return item


static func _validate_action(action: ActionDef, family: StringName, category: StringName,
		id: StringName, lane: StringName, issues: ValidationResult) -> void:
	if action == null:
		issues.add(ValidationResult.CODE_NULL_VALUE, String(family), String(category), "Required trial action.")
		return
	issues.merge(action.validate())
	if action.action_id != id or action.origin_family_id != family or action.category != category:
		issues.add(ValidationResult.CODE_UNKNOWN_KIND, String(family), String(category),
			"Authored action identity must match its trial family and role.")
	if action.cooldown_group != lane or action.resource_id != &"" or action.resource_cost != 0 			or (category == ActionDef.WEAPON_ACTIVE and action.cooldown_ticks <= 0):
		issues.add(ValidationResult.CODE_OUT_OF_RANGE, String(family), String(category),
			"Use the stable category lane and a cooldown-only weapon active.")
