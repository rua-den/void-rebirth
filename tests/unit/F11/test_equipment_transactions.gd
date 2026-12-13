extends GutTest
## F11-T02: slots, atomic equip/unequip/swap over the F10 Inventory, discard guard, snapshot/restore.

var _catalog: ItemCatalog
var _inv: Inventory
var _eq: Equipment


func before_each() -> void:
	_catalog = ItemCatalog.fixture()
	_inv = Inventory.create(&"hero", _catalog)
	_eq = Equipment.create(_inv, _catalog, &"hero")


func _add(template: StringName) -> String:
	return _inv.admit(template).item_instance_id


func _state() -> Array:
	return [_inv.snapshot(), _eq.snapshot()]


func test_create_validates() -> void:
	assert_null(Equipment.create(null, _catalog, &"hero"))
	assert_null(Equipment.create(_inv, null, &"hero"))
	assert_null(Equipment.create(_inv, _catalog, &""))
	assert_eq(_eq.item_in(&"weapon"), "")


func test_equip_moves_item_out_of_inventory_into_its_slot() -> void:
	var blade: String = _add(&"rusted_blade")
	var result: EquipmentResult = _eq.equip(blade)
	assert_true(result.ok)
	assert_eq(result.slot, &"weapon")
	assert_eq(_eq.item_in(&"weapon"), blade)
	assert_eq(_eq.template_in(&"weapon"), &"rusted_blade")
	assert_true(_eq.is_equipped(blade))
	assert_false(_inv.has_item(blade))
	assert_eq(_inv.size(), 0, "equipped items do not count toward capacity")


func test_repeated_equip_is_rejected_without_duplicate_or_stacking() -> void:
	var blade: String = _add(&"rusted_blade")
	_eq.equip(blade)
	var before: Array = _state()
	var again: EquipmentResult = _eq.equip(blade)
	assert_false(again.ok)
	assert_eq(again.error, EquipmentResult.ERROR_ALREADY_EQUIPPED)
	assert_eq(_state(), before)
	assert_eq(_eq.contributions().size(), 1)


func test_unknown_item_and_slot_errors_change_nothing() -> void:
	var blade: String = _add(&"rusted_blade")
	var before: Array = _state()
	assert_eq(_eq.equip("hero#99").error, EquipmentResult.ERROR_UNKNOWN_ITEM)
	assert_eq(_eq.equip("").error, EquipmentResult.ERROR_UNKNOWN_ITEM)
	assert_eq(_eq.equip(blade, &"helmet").error, EquipmentResult.ERROR_UNKNOWN_SLOT)
	assert_eq(_eq.equip(blade, &"armor").error, EquipmentResult.ERROR_WRONG_SLOT)
	assert_eq(_eq.unequip(&"helmet").error, EquipmentResult.ERROR_UNKNOWN_SLOT)
	assert_eq(_eq.unequip(&"weapon").error, EquipmentResult.ERROR_SLOT_EMPTY)
	assert_eq(_state(), before)


func test_explicit_matching_slot_is_accepted() -> void:
	var blade: String = _add(&"rusted_blade")
	assert_true(_eq.equip(blade, &"weapon").ok)


func test_unequip_returns_item_to_inventory_end() -> void:
	var blade: String = _add(&"rusted_blade")
	var other: String = _add(&"bone_charm")
	_eq.equip(blade)
	var result: EquipmentResult = _eq.unequip(&"weapon")
	assert_true(result.ok)
	assert_eq(result.item_instance_id, blade)
	assert_eq(_inv.item_ids(), [other, blade])
	assert_eq(_inv.template_of(blade), &"rusted_blade")
	assert_eq(_eq.item_in(&"weapon"), "")
	assert_false(_eq.is_equipped(blade))


func test_unequip_with_full_inventory_fails_with_no_change() -> void:
	var small: Inventory = Inventory.create(&"hero", _catalog, 2)
	var eq: Equipment = Equipment.create(small, _catalog, &"hero")
	var blade: String = small.admit(&"rusted_blade").item_instance_id
	eq.equip(blade)
	small.admit(&"bone_charm")
	small.admit(&"patched_hide")
	assert_true(small.is_full())
	var before: Array = [small.snapshot(), eq.snapshot()]
	var result: EquipmentResult = eq.unequip(&"weapon")
	assert_false(result.ok)
	assert_eq(result.error, EquipmentResult.ERROR_INVENTORY_FULL)
	assert_eq([small.snapshot(), eq.snapshot()], before)
	assert_eq(eq.item_in(&"weapon"), blade)


func test_swap_is_atomic_and_old_item_takes_new_items_position() -> void:
	var a: String = _add(&"rusted_blade")
	var filler: String = _add(&"bone_charm")
	var b: String = _add(&"iron_falchion")
	var tail: String = _add(&"patched_hide")
	_eq.equip(a)
	assert_eq(_inv.item_ids(), [filler, b, tail])
	var result: EquipmentResult = _eq.equip(b)
	assert_true(result.ok)
	assert_eq(result.replaced_item_instance_id, a)
	assert_eq(_inv.item_ids(), [filler, a, tail], "old item at the new item's former index")
	assert_eq(_eq.item_in(&"weapon"), b)


func test_swap_works_with_a_completely_full_inventory() -> void:
	var small: Inventory = Inventory.create(&"hero", _catalog, 2)
	var eq: Equipment = Equipment.create(small, _catalog, &"hero")
	var a: String = small.admit(&"rusted_blade").item_instance_id
	eq.equip(a)
	var b: String = small.admit(&"iron_falchion").item_instance_id
	small.admit(&"bone_charm")
	assert_true(small.is_full())
	var result: EquipmentResult = eq.equip(b)
	assert_true(result.ok, "swap never needs extra capacity")
	assert_eq(small.size(), 2)
	assert_true(small.has_item(a))
	assert_eq(eq.item_in(&"weapon"), b)


func test_no_item_lost_or_duplicated_over_many_operations() -> void:
	var ids: Array[String] = [_add(&"rusted_blade"), _add(&"iron_falchion"), _add(&"warden_edge"), _add(&"patched_hide")]
	for round_index: int in 3:
		for id: String in ids:
			_eq.equip(id)
			_eq.equip(id)
		_eq.unequip(&"weapon")
		_eq.unequip(&"armor")
	var all: Array[String] = _inv.item_ids()
	for slot: StringName in Equipment.SLOT_ORDER:
		if _eq.item_in(slot) != "":
			all.append(_eq.item_in(slot))
	all.sort()
	var expected: Array[String] = ids.duplicate()
	expected.sort()
	assert_eq(all, expected)


func test_discard_guard_blocks_equipped_and_allows_unequipped() -> void:
	var blade: String = _add(&"rusted_blade")
	var charm: String = _add(&"bone_charm")
	_eq.equip(blade)
	var blocked: InventoryDiscardResult = _inv.discard(blade, _eq.equipped_query())
	assert_false(blocked.ok)
	assert_eq(blocked.error, InventoryDiscardResult.ERROR_ITEM_EQUIPPED)
	assert_true(_eq.is_equipped(blade))
	assert_true(_inv.discard(charm, _eq.equipped_query()).ok)
	_eq.unequip(&"weapon")
	assert_true(_inv.discard(blade, _eq.equipped_query()).ok)


func test_snapshot_restore_roundtrip_matches_d07_addendum_shape() -> void:
	var blade: String = _add(&"warden_edge")
	var plate: String = _add(&"hollow_plate")
	_eq.equip(blade)
	_eq.equip(plate)
	var data: Dictionary = _eq.snapshot()
	assert_eq(
		data["equipment"],
		{
			"weapon": {"item_instance_id": blade, "template_id": "warden_edge"},
			"armor": {"item_instance_id": plate, "template_id": "hollow_plate"},
		}
	)
	assert_eq(Equipment.create(_inv, _catalog, &"hero").snapshot(), {"equipment": {}})
	var inv2: Inventory = Inventory.create(&"hero", _catalog)
	assert_true(inv2.restore(_inv.snapshot()).is_valid())  # Inventory first, then Equipment
	var eq2: Equipment = Equipment.create(inv2, _catalog, &"hero")
	var restored: EquipmentRestoreResult = eq2.restore(data)
	assert_true(restored.loaded)
	assert_true(restored.notices.is_valid())
	assert_eq(eq2.snapshot(), data)
	assert_eq(eq2.contributions().size(), 2)


func _rec(id: String, template: String) -> Dictionary:
	return {"item_instance_id": id, "template_id": template}


func test_restore_drops_invalid_entries_with_notice_and_keeps_valid_ones() -> void:
	var in_inventory: String = _add(&"bone_charm")  # hero#1
	_add(&"rusted_blade")  # counter 2
	_add(&"rusted_blade")  # counter 3
	var cases: Dictionary = {
		"helmet": _rec("hero#2", "rusted_blade"),
		"armor": _rec("hero#2", "rusted_blade"),  # wrong slot
		"trinket": _rec(in_inventory, "bone_charm"),  # also in inventory
	}
	var data: Dictionary = {"equipment": cases}
	data["equipment"]["weapon"] = _rec("other#1", "rusted_blade")  # foreign character (R1)
	var result: EquipmentRestoreResult = _eq.restore(data)
	assert_true(result.loaded)
	assert_eq(result.dropped_slots.size(), 4)
	assert_eq(result.notices.issues.size(), 4)
	assert_eq(_eq.snapshot(), {"equipment": {}})
	assert_true(_inv.discard("hero#2", _eq.equipped_query()).ok)
	assert_true(_inv.discard("hero#3", _eq.equipped_query()).ok)
	var mixed: Dictionary = {
		"equipment":
		{
			"weapon": _rec("hero#2", "rusted_blade"),
			"armor": _rec("hero#9", "hollow_plate"),  # beyond counter
			"trinket": _rec("hero#3", "unknown_thing"),
		}
	}
	var partial: EquipmentRestoreResult = _eq.restore(mixed)
	assert_true(partial.loaded)
	assert_eq(partial.dropped_slots, [&"armor", &"trinket"])
	assert_eq(_eq.item_in(&"weapon"), "hero#2")
	assert_false(_eq.restore({"equipment": {"weapon": _rec("hero#2", "rusted_blade"), "armor": _rec("hero#2", "hollow_plate")}}).dropped_slots.is_empty(), "duplicate id across slots dropped")


func test_restore_rejects_malformed_container_without_changes() -> void:
	_add(&"rusted_blade")
	_eq.equip("hero#1")
	var before: Dictionary = _eq.snapshot()
	for data: Dictionary in [{}, {"equipment": []}, {"equipment": null}]:
		var result: EquipmentRestoreResult = _eq.restore(data)
		assert_false(result.loaded)
		assert_false(result.notices.is_valid())
		assert_eq(_eq.snapshot(), before)
	var bad_entry: EquipmentRestoreResult = _eq.restore({"equipment": {"weapon": "hero#1"}})
	assert_true(bad_entry.loaded)
	assert_eq(bad_entry.dropped_slots, [&"weapon"])
