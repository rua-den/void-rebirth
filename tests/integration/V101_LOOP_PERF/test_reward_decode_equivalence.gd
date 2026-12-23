extends GutTest
## P0-WP13: the reward step decodes its candidate against the runtime's own detached
## catalog. That must give the same owner as the full decode and refuse the same graphs.

const Equivalence := preload("res://tests/integration/V101_LOOP_PERF/test_reward_batch_equivalence.gd")


## A full Pack of real trial rolls with one weapon equipped, in the wire shape.
func _full_pack() -> Dictionary:
	var helper := Equivalence.new()
	var fixture: Dictionary = helper._fixture(71)
	var rng: RandomNumberGenerator = helper._rng(71)
	var all: Array[Dictionary] = helper._claims(400)
	helper.free()
	var profile: Dictionary = fixture.profile
	var items: V101ProfileItems = fixture.items
	for claim: Dictionary in all:
		if items.inventory(&"char_1").size() == V101ProfileItems.PACK_CAPACITY:
			break
		var diag := ValidationResult.new()
		var staged := V101ConquestRewards.stage(profile, items, [claim], ExpFixtureData.w1_table(),
			fixture.pilot, rng, diag)
		assert_true(diag.is_valid(), diag.summary())
		profile = staged.profile
		items = staged.items
		rng.state = staged.rng_state
	assert_eq(items.inventory(&"char_1").size(), V101ProfileItems.PACK_CAPACITY, "Fixture Pack is full.")
	var diag := ValidationResult.new()
	var policy := V101W2PlaytestPolicy.create_reward_kit(diag)
	var catalog := policy.catalog(diag)
	var worn := items.inventory(&"char_1")[0]
	var row: Dictionary = profile.characters.char_1
	var slot: String = String(catalog[items.item(worn).template_id()].slot_id)
	row.inventory.erase(String(worn))
	row.equipment[slot] = String(worn)
	return {"profile": profile, "catalog": catalog}


func _wire(owner: V101ProfileItems) -> String:
	var diag := ValidationResult.new()
	var graph := V101ItemWireCodec.encode_item_fields(owner, diag)
	graph["location"] = V101ItemWireCodec.encode_location(owner, &"char_1")
	assert_true(diag.is_valid(), diag.summary())
	return JSON.stringify(graph)


func test_detached_catalog_decode_equals_full_decode() -> void:
	var pack := _full_pack()
	var full_diag := ValidationResult.new()
	var fast_diag := ValidationResult.new()
	var full := V101ItemWireCodec.decode(pack.profile, pack.catalog, full_diag)
	var fast := V101ItemWireCodec.decode(pack.profile, pack.catalog, fast_diag, true)
	assert_not_null(full, full_diag.summary())
	assert_not_null(fast, fast_diag.summary())
	if full == null or fast == null:
		return
	assert_eq(fast_diag.summary(), full_diag.summary())
	assert_eq(_wire(fast), _wire(full), "Same items, rolls, locations, counter and bytes.")
	assert_eq(_wire(fast).length() > 1000, true)


## item() no longer re-validates the template; it must still equal a fully validated copy.
func test_item_copy_equals_a_fully_validated_item() -> void:
	var pack := _full_pack()
	var owner := V101ItemWireCodec.decode(pack.profile, pack.catalog, ValidationResult.new(), true)
	assert_not_null(owner)
	if owner == null:
		return
	for id: StringName in owner.item_ids():
		var copy := owner.item(id)
		var diag := ValidationResult.new()
		var checked := V101ItemInstance.create(id, pack.catalog[copy.template_id()], copy.quality_id(),
			copy.roll_schema_version(), copy.main_stats(), copy.affixes(), diag)
		assert_true(diag.is_valid() and checked != null, diag.summary())
		var record: Dictionary = pack.profile.item_instances[String(id)]
		assert_eq(String(copy.template_id()), record.template_id)
		assert_eq(String(copy.quality_id()), record.quality_id)
		assert_eq(copy.main_stats().size(), record.main_stats.size())
		assert_eq(copy.affixes().size(), record.affixes.size())


func _corruptions() -> Dictionary:
	var pick := func(p: Dictionary) -> Dictionary:
		return p.item_instances[p.characters.char_1.inventory[0]]
	return {
		"unknown template": func(p: Dictionary) -> void: pick.call(p).template_id = "w2_missing",
		"unsupported quality": func(p: Dictionary) -> void: pick.call(p).quality_id = "mythic",
		"wrong roll schema": func(p: Dictionary) -> void: pick.call(p).roll_schema_version = 7,
		"roll outside rules": func(p: Dictionary) -> void: pick.call(p).main_stats[0].value = 999999,
		"wrong main count": func(p: Dictionary) -> void: pick.call(p).main_stats.clear(),
		"dangling reference": func(p: Dictionary) -> void: p.characters.char_1.inventory[0] = "item_9999",
		"duplicate location": func(p: Dictionary) -> void:
			p.characters.char_1.inventory[1] = p.characters.char_1.inventory[0],
		"unowned item": func(p: Dictionary) -> void: p.characters.char_1.inventory.pop_back(),
		"counter behind": func(p: Dictionary) -> void: p.next_item_counter = 2,
		"wrong equipment slot": func(p: Dictionary) -> void:
			var held: String = p.characters.char_1.inventory.pop_back()
			p.characters.char_1.equipment = {"ring_of_nowhere": held},
	}


func test_both_decodes_refuse_the_same_corrupt_graphs() -> void:
	var pack := _full_pack()
	var cases := _corruptions()
	for label: String in cases:
		var bad: Dictionary = pack.profile.duplicate(true)
		cases[label].call(bad)
		var full_diag := ValidationResult.new()
		var fast_diag := ValidationResult.new()
		assert_null(V101ItemWireCodec.decode(bad, pack.catalog, full_diag), label)
		assert_null(V101ItemWireCodec.decode(bad, pack.catalog, fast_diag, true), label)
		assert_false(fast_diag.is_valid(), label)
		assert_eq(fast_diag.summary(), full_diag.summary(), label)
