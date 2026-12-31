class_name GearScore
extends RefCounted
## V101-D94 / LOOP_SYSTEMS 7.2: the sum of the equipped items' own power, read from the same
## contribution rows the stat calculator uses (`V101ItemInstance.score`). Derived, never saved.

## floor(0.9 x the lowest five-profession score of eight minimum-roll Bronze items) of
## Tier III (192) and Tier IV (306). Temporary tuning; pinned by a test that derives both.
const G2: int = 172
const G3: int = 275


static func of_items(equipped: Array[V101ItemInstance]) -> int:
	var total := 0
	for item: V101ItemInstance in equipped:
		total += item.score()
	return total


static func of_character(items: V101ProfileItems, character: StringName) -> int:
	var equipped: Array[V101ItemInstance] = []
	for id: StringName in items.equipment(character).values():
		equipped.append(items.item(id))
	return of_items(equipped)
