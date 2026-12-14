class_name V1Roster
extends RefCounted
## Explicit V1 default character records, separate from class definitions.
## Existing persistent IDs and item ownership prefixes are intentionally stable.
## Future roster/content expansion must not derive a character ID from a class.

const CLASS_IDS: Array[StringName] = [&"warrior", &"mage"]
const _CHARACTERS := {&"warrior": &"player_warrior", &"mage": &"player_mage"}


static func character_id_for_class(class_id: StringName) -> StringName:
	return StringName(_CHARACTERS.get(class_id, &""))


static func class_for_character(character_id: StringName) -> StringName:
	for class_id: StringName in CLASS_IDS:
		if character_id_for_class(class_id) == character_id:
			return class_id
	return &""


static func matches(character_id: StringName, class_id: StringName) -> bool:
	return character_id != &"" and character_id_for_class(class_id) == character_id
