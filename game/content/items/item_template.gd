class_name ItemTemplate
extends Resource
## Authored item template (D08/D09): one slot, one tier, a list of modifiers. Read-only by
## contract; runtime inventories store only template ids and never alias this Resource.

const SLOT_WEAPON: StringName = &"weapon"
const SLOT_ARMOR: StringName = &"armor"
const SLOT_TRINKET: StringName = &"trinket"
const KNOWN_SLOTS: Array[StringName] = [SLOT_WEAPON, SLOT_ARMOR, SLOT_TRINKET]

@export var template_id: StringName = &""
@export var slot: StringName = &""
@export var tier: int = 1
@export var modifiers: Array[ItemModifier] = []


static func create(
	p_id: StringName, p_slot: StringName, p_tier: int, p_modifiers: Array[ItemModifier]
) -> ItemTemplate:
	var template := ItemTemplate.new()
	template.template_id = p_id
	template.slot = p_slot
	template.tier = p_tier
	template.modifiers = p_modifiers
	return template


func validate() -> ValidationResult:
	var result := ValidationResult.new()
	var source: String = String(template_id)
	if template_id == &"":
		result.add(ValidationResult.CODE_EMPTY_ID, source, "template_id", "Template id must be nonempty.")
	if not KNOWN_SLOTS.has(slot):
		result.add(ValidationResult.CODE_UNKNOWN_KIND, source, "slot", "Slot must be weapon, armor or trinket.")
	if tier < 1 or tier > 3:
		result.add(ValidationResult.CODE_OUT_OF_RANGE, source, "tier", "Tier must be 1..3.")
	if modifiers.is_empty():
		result.add(ValidationResult.CODE_EMPTY_ID, source, "modifiers", "Template needs at least one modifier.")
	for index: int in modifiers.size():
		var modifier: ItemModifier = modifiers[index]
		var path: String = "modifiers[%d]" % index
		if modifier == null:
			result.add(ValidationResult.CODE_NULL_VALUE, source, path, "Modifier must not be null.")
			continue
		if not ItemModifier.KNOWN_STATS.has(modifier.stat):
			result.add(ValidationResult.CODE_UNKNOWN_KIND, source, path + ".stat", "Unknown stat.")
		if not ItemModifier.KNOWN_KINDS.has(modifier.kind):
			result.add(ValidationResult.CODE_UNKNOWN_KIND, source, path + ".kind", "Kind must be flat or pct.")
		if modifier.value <= 0:
			result.add(ValidationResult.CODE_NOT_POSITIVE, source, path + ".value", "Value must be positive.")
	return result
