class_name EquipmentResult
extends RefCounted
## Outcome of an Equipment transaction. On ok == false nothing changed (inventory, equipment,
## stats and HP). stat_change is set only by the *_on actor variants after F02 accepted it.

const ERROR_NONE: StringName = &""
const ERROR_UNKNOWN_ITEM: StringName = &"unknown_item"
const ERROR_UNKNOWN_SLOT: StringName = &"unknown_slot"
const ERROR_WRONG_SLOT: StringName = &"wrong_slot"
const ERROR_ALREADY_EQUIPPED: StringName = &"already_equipped"
const ERROR_SLOT_EMPTY: StringName = &"slot_empty"
const ERROR_INVENTORY_FULL: StringName = &"inventory_full"
const ERROR_INVENTORY_REJECTED: StringName = &"inventory_rejected"
const ERROR_ACTOR_DEAD: StringName = &"actor_dead"
const ERROR_STAT_REJECTED: StringName = &"stat_rejected"

var ok: bool = false
var error: StringName = ERROR_NONE
var slot: StringName = &""
## The item now in the slot (equip) or the item that left it (unequip).
var item_instance_id: String = ""
## Swap only: the item that returned to the inventory.
var replaced_item_instance_id: String = ""
var stat_change: StatChangeResult = null
