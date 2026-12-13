class_name LootDelivery
extends RefCounted
## Composes entitlement -> roll -> admit for one kill (D06/D11-c). A duplicate key returns before
## any RNG draw. Rejection by a full inventory happens after the roll, so draws are unchanged.

const STATUS_DUPLICATE: StringName = &"duplicate"
const STATUS_INVALID: StringName = &"invalid"
const STATUS_NO_DROP: StringName = &"no_drop"
const STATUS_ADMITTED: StringName = &"admitted"
const STATUS_REJECTED: StringName = &"rejected"

var status: StringName = &""
var roll: LootRollResult
var admit: InventoryAdmitResult


static func deliver_normal(
	ledger: RewardEntitlementLedger,
	key: RewardEntitlementKey,
	roller: LootRoller,
	inventory: Inventory,
	enemy_type: StringName,
	wave: int,
	is_farm: bool,
	rng: RandomNumberGenerator
) -> LootDelivery:
	var out := LootDelivery.new()
	if not _grant(out, ledger, key):
		return out
	out.roll = roller.roll_normal(enemy_type, wave, is_farm, inventory.is_first_kill(), rng)
	_finish(out, ledger, key, inventory)
	return out


static func deliver_boss(
	ledger: RewardEntitlementLedger,
	key: RewardEntitlementKey,
	roller: LootRoller,
	inventory: Inventory,
	rng: RandomNumberGenerator
) -> LootDelivery:
	var out := LootDelivery.new()
	if not _grant(out, ledger, key):
		return out
	out.roll = roller.roll_boss(rng)
	_finish(out, ledger, key, inventory)
	return out


static func _grant(out: LootDelivery, ledger: RewardEntitlementLedger, key: RewardEntitlementKey) -> bool:
	if key == null or not key.is_valid():
		out.status = STATUS_INVALID
		return false
	if ledger.has_granted(key):
		out.status = STATUS_DUPLICATE
		return false
	return true


## The key is spent only after a valid roll, so invalid input does not burn an entitlement.
static func _finish(
	out: LootDelivery, ledger: RewardEntitlementLedger, key: RewardEntitlementKey, inventory: Inventory
) -> void:
	if not out.roll.is_ok():
		out.status = STATUS_INVALID
		return
	ledger.grant(key)
	if not out.roll.dropped:
		out.status = STATUS_NO_DROP
	else:
		out.admit = inventory.admit(out.roll.template_id)
		out.status = STATUS_ADMITTED if out.admit.is_accepted() else STATUS_REJECTED
