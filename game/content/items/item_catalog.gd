class_name ItemCatalog
extends Resource
## Authored item templates (D08 item table, fixture-v1-delegated-2026-12-13: temporary balance).

const FIXTURE_LABEL: StringName = &"fixture-v1-delegated-2026-12-13"

@export var templates: Array[ItemTemplate] = []


static func fixture() -> ItemCatalog:
	var catalog := ItemCatalog.new()
	var f: StringName = ItemModifier.KIND_FLAT
	var p: StringName = ItemModifier.KIND_PCT
	var hp: StringName = ItemModifier.STAT_MAX_HP
	var atk: StringName = ItemModifier.STAT_ATTACK
	var dfn: StringName = ItemModifier.STAT_DEFENSE
	catalog.templates = [
		_t(&"rusted_blade", ItemTemplate.SLOT_WEAPON, 1, [ItemModifier.create(atk, f, 5)]),
		_t(&"patched_hide", ItemTemplate.SLOT_ARMOR, 1, [ItemModifier.create(hp, f, 30), ItemModifier.create(dfn, f, 1)]),
		_t(&"bone_charm", ItemTemplate.SLOT_TRINKET, 1, [ItemModifier.create(hp, p, 5)]),
		_t(&"iron_falchion", ItemTemplate.SLOT_WEAPON, 2, [ItemModifier.create(atk, f, 12)]),
		_t(&"ironbound_mail", ItemTemplate.SLOT_ARMOR, 2, [ItemModifier.create(hp, f, 70), ItemModifier.create(dfn, f, 3)]),
		_t(&"ember_sigil", ItemTemplate.SLOT_TRINKET, 2, [ItemModifier.create(atk, p, 8)]),
		_t(&"warden_edge", ItemTemplate.SLOT_WEAPON, 3, [ItemModifier.create(atk, f, 22), ItemModifier.create(atk, p, 10)]),
		_t(&"hollow_plate", ItemTemplate.SLOT_ARMOR, 3, [ItemModifier.create(hp, f, 130), ItemModifier.create(dfn, f, 6), ItemModifier.create(hp, p, 10)]),
		_t(&"void_shard", ItemTemplate.SLOT_TRINKET, 3, [ItemModifier.create(atk, p, 12), ItemModifier.create(hp, p, 8)]),
	]
	return catalog


static func _t(
	id: StringName, slot: StringName, tier: int, mods: Array[ItemModifier]
) -> ItemTemplate:
	return ItemTemplate.create(id, slot, tier, mods)


func has_template(template_id: StringName) -> bool:
	return find_template(template_id) != null


func find_template(template_id: StringName) -> ItemTemplate:
	for template: ItemTemplate in templates:
		if template != null and template.template_id == template_id:
			return template
	return null


func validate() -> ValidationResult:
	var result := ValidationResult.new()
	var seen: Dictionary = {}
	for index: int in templates.size():
		var template: ItemTemplate = templates[index]
		var path: String = "templates[%d]" % index
		if template == null:
			result.add(ValidationResult.CODE_NULL_VALUE, "item_catalog", path, "Template must not be null.")
			continue
		for issue: ValidationIssue in template.validate().issues:
			result.add(issue.code, issue.source_id, path + "." + issue.field_path, issue.message)
		if seen.has(template.template_id):
			result.add(ValidationResult.CODE_DUPLICATE_ID, String(template.template_id), path + ".template_id", "Duplicate template id.")
		seen[template.template_id] = true
	return result
