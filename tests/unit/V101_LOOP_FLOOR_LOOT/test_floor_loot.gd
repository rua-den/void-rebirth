extends GutTest
## The run-only floor container: oldest first, capped at 20, ids never reused.


func _entry(template: String) -> FloorLoot.Entry:
	var entry := FloorLoot.Entry.new()
	entry.template_id = StringName(template)
	return entry


func _ids(floor_loot: FloorLoot) -> Array:
	return floor_loot.entries().map(func(entry: FloorLoot.Entry) -> int: return entry.floor_id)


func test_keeps_twenty_and_drops_the_oldest_first() -> void:
	var floor_loot := FloorLoot.new()
	for index: int in 23:
		assert_eq(floor_loot.add(_entry("t%d" % index)), index + 1)
	assert_eq(floor_loot.entries().size(), FloorLoot.CAPACITY)
	assert_eq(_ids(floor_loot), range(4, 24))
	assert_null(floor_loot.find(3))
	assert_eq(floor_loot.find(4).template_id, &"t3")


func test_remove_takes_one_entry_and_ids_stay_monotonic_after_clear() -> void:
	var floor_loot := FloorLoot.new()
	floor_loot.add(_entry("a"))
	floor_loot.add(_entry("b"))
	floor_loot.remove(1)
	floor_loot.remove(1)
	floor_loot.remove(99)
	assert_eq(_ids(floor_loot), [2])
	floor_loot.clear()
	assert_eq(floor_loot.entries(), [] as Array[FloorLoot.Entry])
	assert_eq(floor_loot.add(_entry("c")), 3)
