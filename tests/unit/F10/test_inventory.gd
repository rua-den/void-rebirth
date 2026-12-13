extends GutTest
## D06 capacity/overflow, D14 discard, D07 shape and D11-c item identity.

var _catalog: ItemCatalog
var _inv: Inventory


func before_each() -> void:
	_catalog = ItemCatalog.fixture()
	_inv = Inventory.create(&"hero", _catalog)


func _never(_id: String) -> bool:
	return false


func _fill() -> void:
	for i: int in 24:
		_inv.admit(&"rusted_blade")


func test_create_validates() -> void:
	assert_null(Inventory.create(&"", _catalog))
	assert_null(Inventory.create(&"hero", null))
	assert_null(Inventory.create(&"hero", _catalog, 0))
	assert_eq(_inv.capacity(), 24)
	assert_true(_inv.is_first_kill())


func test_admit_assigns_stable_sequential_ids() -> void:
	var a: InventoryAdmitResult = _inv.admit(&"rusted_blade")
	var b: InventoryAdmitResult = _inv.admit(&"bone_charm")
	assert_eq(a.status, InventoryAdmitResult.STATUS_ACCEPTED)
	assert_eq(a.item_instance_id, "hero#1")
	assert_eq(b.item_instance_id, "hero#2")
	assert_eq(_inv.item_ids(), ["hero#1", "hero#2"])
	assert_eq(_inv.template_of("hero#2"), &"bone_charm")
	assert_false(_inv.is_first_kill())
	assert_eq(_inv.item_counter(), 2)


func test_admit_up_to_capacity_then_reject_full() -> void:
	for i: int in 23:
		assert_true(_inv.admit(&"rusted_blade").is_accepted())
	assert_true(_inv.admit(&"rusted_blade").is_accepted(), "at capacity boundary: slot 24 accepted")
	assert_true(_inv.is_full())
	var rejected: InventoryAdmitResult = _inv.admit(&"warden_edge")
	assert_eq(rejected.status, InventoryAdmitResult.STATUS_REJECTED_FULL)
	assert_eq(rejected.event_type, &"loot_rejected")
	assert_eq(rejected.item_instance_id, "")
	assert_eq(_inv.size(), 24)
	assert_eq(_inv.item_counter(), 24, "rejected item consumes no id")


func test_invalid_template_rejected_without_change() -> void:
	var result: InventoryAdmitResult = _inv.admit(&"nope")
	assert_eq(result.status, InventoryAdmitResult.STATUS_REJECTED_INVALID)
	assert_eq(_inv.size(), 0)
	assert_eq(_inv.item_counter(), 0)


func test_discard_removes_and_frees_slot_without_reusing_id() -> void:
	_fill()
	var result: InventoryDiscardResult = _inv.discard("hero#5", _never)
	assert_true(result.ok)
	assert_eq(result.template_id, &"rusted_blade")
	assert_eq(_inv.size(), 23)
	assert_false(_inv.has_item("hero#5"))
	var next: InventoryAdmitResult = _inv.admit(&"bone_charm")
	assert_eq(next.item_instance_id, "hero#25")
	assert_eq(_inv.item_ids()[23], "hero#25", "appended at the end; order of others preserved")


func test_discard_unknown_is_typed_error_and_atomic() -> void:
	_inv.admit(&"rusted_blade")
	var before: Dictionary = _inv.snapshot()
	var result: InventoryDiscardResult = _inv.discard("hero#99", _never)
	assert_false(result.ok)
	assert_eq(result.error, InventoryDiscardResult.ERROR_UNKNOWN_ITEM)
	assert_eq(_inv.snapshot(), before)


func test_discard_equipped_is_typed_error_and_atomic() -> void:
	_inv.admit(&"rusted_blade")
	var before: Dictionary = _inv.snapshot()
	var equipped: Callable = func(id: String) -> bool: return id == "hero#1"
	var result: InventoryDiscardResult = _inv.discard("hero#1", equipped)
	assert_false(result.ok)
	assert_eq(result.error, InventoryDiscardResult.ERROR_ITEM_EQUIPPED)
	assert_eq(_inv.snapshot(), before)
	assert_true(_inv.has_item("hero#1"))


func test_discard_without_equipped_query_fails_safe() -> void:
	_inv.admit(&"rusted_blade")
	var result: InventoryDiscardResult = _inv.discard("hero#1", Callable())
	assert_eq(result.error, InventoryDiscardResult.ERROR_NO_EQUIPPED_QUERY)
	assert_eq(_inv.size(), 1)


func test_full_inventory_recovers_after_discard() -> void:
	_fill()
	assert_eq(_inv.admit(&"bone_charm").status, InventoryAdmitResult.STATUS_REJECTED_FULL)
	assert_true(_inv.discard("hero#1", _never).ok)
	assert_true(_inv.admit(&"bone_charm").is_accepted())


func test_double_discard_second_is_unknown() -> void:
	_inv.admit(&"rusted_blade")
	assert_true(_inv.discard("hero#1", _never).ok)
	assert_eq(_inv.discard("hero#1", _never).error, InventoryDiscardResult.ERROR_UNKNOWN_ITEM)


func test_snapshot_shape_and_restore_roundtrip() -> void:
	_inv.admit(&"rusted_blade")
	_inv.admit(&"void_shard")
	_inv.discard("hero#1", _never)
	var snap: Dictionary = _inv.snapshot()
	assert_eq(snap, {"inventory": [{"item_instance_id": "hero#2", "template_id": "void_shard"}], "item_counter": 2})
	var json_trip: Variant = JSON.parse_string(JSON.stringify(snap))
	var other: Inventory = Inventory.create(&"hero", _catalog)
	assert_true(other.restore(json_trip).is_valid())
	assert_eq(other.snapshot(), snap)
	assert_eq(other.admit(&"bone_charm").item_instance_id, "hero#3", "counter survives restore")


func test_snapshot_does_not_alias_live_state() -> void:
	_inv.admit(&"rusted_blade")
	var snap: Dictionary = _inv.snapshot()
	snap["inventory"][0]["template_id"] = "tampered"
	snap["inventory"].clear()
	assert_eq(_inv.template_of("hero#1"), &"rusted_blade")
	assert_eq(_inv.size(), 1)


func test_restore_rejects_bad_data_and_leaves_state_unchanged() -> void:
	_inv.admit(&"rusted_blade")
	var before: Dictionary = _inv.snapshot()
	var bad_cases: Array[Dictionary] = [
		{},
		{"inventory": [], "item_counter": -1},
		{"inventory": [{"item_instance_id": "hero#1", "template_id": "nope"}], "item_counter": 1},
		{"inventory": [{"item_instance_id": "hero#1", "template_id": "bone_charm"}, {"item_instance_id": "hero#1", "template_id": "bone_charm"}], "item_counter": 2},
		{"inventory": [{"item_instance_id": "other#1", "template_id": "bone_charm"}], "item_counter": 1},
		{"inventory": [{"item_instance_id": "hero#5", "template_id": "bone_charm"}], "item_counter": 2},
		{"inventory": [{"template_id": "bone_charm"}], "item_counter": 1},
	]
	for index: int in bad_cases.size():
		assert_false(_inv.restore(bad_cases[index]).is_valid(), "case %d" % index)
		assert_eq(_inv.snapshot(), before, "case %d unchanged" % index)


func test_restore_rejects_over_capacity() -> void:
	var items: Array = []
	for i: int in 25:
		items.append({"item_instance_id": "hero#%d" % (i + 1), "template_id": "rusted_blade"})
	assert_true(_inv.restore({"inventory": items, "item_counter": 25}).has_issue(ValidationResult.CODE_OUT_OF_RANGE, "inventory"))
	assert_eq(_inv.size(), 0)
