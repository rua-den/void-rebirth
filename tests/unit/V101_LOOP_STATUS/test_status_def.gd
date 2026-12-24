extends GutTest
## V101-D53 authored status data: validation on the definition and on ActionDef.


func _valid(def: StatusDef) -> bool:
	return def.validate("status", "statuses").is_valid()


func test_only_the_five_ids_with_bounded_magnitude_and_duration() -> void:
	assert_eq(StatusDef.IDS, [&"slow", &"burn", &"stun", &"armor_break", &"haste"] as Array[StringName])
	var cases := [
		[&"poison", 100, 10, false], [&"", 100, 10, false],
		[&"slow", 0, 10, false], [&"slow", 1, 1, true], [&"slow", 10000, 10, true], [&"slow", 10001, 10, false],
		[&"armor_break", 0, 10, false], [&"armor_break", 10000, 10, true], [&"armor_break", 10001, 10, false],
		[&"haste", -1, 10, false], [&"haste", 10000, 10, true], [&"haste", 10001, 10, false],
		[&"burn", 0, 10, false], [&"burn", 1000000, 10, true], [&"burn", 1000001, 10, false],
		[&"stun", 0, 1, true], [&"stun", 0, 30, true], [&"stun", 0, 31, false], [&"stun", 1, 10, false],
		[&"slow", 100, 0, false], [&"slow", 100, ActionTiming.MAX_BASE_TICKS + 1, false],
	]
	for row: Array in cases:
		assert_eq(_valid(StatusDef.create(row[0], row[1], row[2])), row[3], str(row))
	assert_true(_valid(StatusDef.create(StatusDef.HASTE, 100, 10, true)))
	assert_false(_valid(StatusDef.create(StatusDef.SLOW, 100, 10, true)), "cast speed is a Haste option")


func test_action_definition_validates_and_detaches_its_lists() -> void:
	var def := ActionDef.new()
	def.action_id = &"a"
	def.cooldown_group = &"a"
	def.origin_family_id = &"sword"
	def.statuses = [StatusDef.create(StatusDef.SLOW, 3000, 90), StatusDef.create(StatusDef.STUN, 0, 18)]
	assert_true(def.validate().is_valid())
	var copy := def.duplicate_def()
	def.statuses[0].magnitude_bps = 1
	assert_eq(copy.statuses[0].magnitude_bps, 3000)
	for bad: Array in [[null], [StatusDef.create(&"poison", 1, 1)],
			[StatusDef.create(StatusDef.SLOW, 1, 1), StatusDef.create(StatusDef.SLOW, 2, 1)]]:
		var broken := copy.duplicate_def()
		broken.statuses.assign(bad)
		assert_false(broken.validate().is_valid(), str(bad.size()))
	var zoneless := copy.duplicate_def()
	zoneless.area_zone_statuses = [StatusDef.create(StatusDef.SLOW, 1, 1)]
	assert_false(zoneless.validate().is_valid(), "zone statuses need a zone")


## V101-D73: only a Haste carries a bounded normal-hit gain, and every copy keeps it.
func test_the_normal_hit_gain_is_validated_and_copied() -> void:
	var haste := StatusDef.create(StatusDef.HASTE, 1000, 10, false, 300)
	assert_true(haste.validate("test", "status").is_valid())
	assert_eq(StatusDef.copy_list([haste] as Array[StatusDef])[0].normal_gain_x100, 300)
	assert_eq(StatusDef.create(StatusDef.HASTE, 1000, 10).normal_gain_x100, 0)
	for bad: StatusDef in [StatusDef.create(StatusDef.HASTE, 1000, 10, false, -1),
			StatusDef.create(StatusDef.SLOW, 1000, 10, false, 1),
			StatusDef.create(StatusDef.HASTE, 1000, 10, false, StatRegistry.MAX_VALUE + 1)]:
		assert_false(bad.validate("test", "status").is_valid(), str(bad.normal_gain_x100))
