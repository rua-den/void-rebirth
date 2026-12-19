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


## P0-WP01 (EXT-06, CONTINUOUS_LOOP_PLAN 4.5): Base class growth per level above 1.
## Rank I classes override this in their own profile later; Lv.1 stays the W2 baseline.
const BASE_GROWTH: Dictionary = {
	&"max_hp": 8,
	&"physical_atk": 1,
	&"magic_atk": 1,
}


## Fresh growth block for the Base profile (detached on every call).
static func base_growth() -> StatBlock:
	var block := StatBlock.new()
	for stat_id: StringName in BASE_GROWTH.keys():
		block.set_integer(stat_id, int(BASE_GROWTH[stat_id]))
	return block
