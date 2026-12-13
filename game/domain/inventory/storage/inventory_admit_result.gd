class_name InventoryAdmitResult
extends RefCounted
## Result of Inventory.admit. A full inventory reports STATUS_REJECTED_FULL with the
## `loot_rejected` event type (D06); nothing is stored and the item counter does not advance.

const STATUS_ACCEPTED: StringName = &"accepted"
const STATUS_REJECTED_FULL: StringName = &"rejected_full"
const STATUS_REJECTED_INVALID: StringName = &"rejected_invalid"
const EVENT_LOOT_REJECTED: StringName = &"loot_rejected"

var status: StringName = &""
var template_id: StringName = &""
## Assigned instance id when accepted, else empty.
var item_instance_id: String = ""
## `loot_rejected` when rejected_full, else empty.
var event_type: StringName = &""


func is_accepted() -> bool:
	return status == STATUS_ACCEPTED
