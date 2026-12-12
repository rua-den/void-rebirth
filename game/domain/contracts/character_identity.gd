class_name CharacterIdentity
extends RefCounted
## Character identity: CharacterId names one persistent character record; ClassId names the
## class that record references. They differ in purpose and are never derived from each other.
## Characters are independent: ownership of level/EXP, inventory, equipment, area unlocks and
## checkpoints is character-local (documented only; those systems are not implemented here).
## There is deliberately no class-switch operation.

const CLASS_WARRIOR: StringName = &"warrior"
const CLASS_MAGE: StringName = &"mage"
const KNOWN_CLASS_IDS: Array[StringName] = [CLASS_WARRIOR, CLASS_MAGE]

var character_id: StringName = &""
var class_id: StringName = &""


static func create(p_character_id: StringName, p_class_id: StringName) -> CharacterIdentity:
	var identity := CharacterIdentity.new()
	identity.character_id = p_character_id
	identity.class_id = p_class_id
	return identity


func equals(other: CharacterIdentity) -> bool:
	return other != null and character_id == other.character_id and class_id == other.class_id


func validate() -> ValidationResult:
	var result := ValidationResult.new()
	var source: String = String(character_id)
	if character_id == &"":
		result.add(
			ValidationResult.CODE_EMPTY_ID, source, "character_id", "Character id must be nonempty."
		)
	if class_id == &"":
		result.add(ValidationResult.CODE_EMPTY_ID, source, "class_id", "Class id must be nonempty.")
	elif not KNOWN_CLASS_IDS.has(class_id):
		result.add(
			ValidationResult.CODE_UNKNOWN_CLASS,
			source,
			"class_id",
			"Class id must be an approved class (warrior or mage)."
		)
	return result


## Validates every identity and rejects duplicate character ids (case-sensitive).
## Two characters may reference the same class; they stay independent records.
static func validate_roster(identities: Array[CharacterIdentity]) -> ValidationResult:
	var result := ValidationResult.new()
	var seen: Dictionary = {}
	for index: int in identities.size():
		var identity: CharacterIdentity = identities[index]
		var path: String = "roster[%d]" % index
		if identity == null:
			result.add(
				ValidationResult.CODE_NULL_VALUE, "roster", path, "Roster entry must not be null."
			)
			continue
		for issue: ValidationIssue in identity.validate().issues:
			result.add(
				issue.code, issue.source_id, path + "." + issue.field_path, issue.message
			)
		if identity.character_id != &"":
			if seen.has(identity.character_id):
				result.add(
					ValidationResult.CODE_DUPLICATE_ID,
					String(identity.character_id),
					path + ".character_id",
					"Duplicate character id."
				)
			seen[identity.character_id] = true
	return result
