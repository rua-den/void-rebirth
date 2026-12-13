class_name InventoryDiscardResult
extends RefCounted
## Result of Inventory.discard (D14). Failure leaves the inventory unchanged.

const ERROR_NONE: StringName = &""
const ERROR_UNKNOWN_ITEM: StringName = &"unknown_item"
const ERROR_ITEM_EQUIPPED: StringName = &"item_equipped"
const ERROR_NO_EQUIPPED_QUERY: StringName = &"no_equipped_query"

var ok: bool = false
var error: StringName = ERROR_NONE
var item_instance_id: String = ""
var template_id: StringName = &""
