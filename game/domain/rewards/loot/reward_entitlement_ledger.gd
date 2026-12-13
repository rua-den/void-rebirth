class_name RewardEntitlementLedger
extends RefCounted
## Grants each entitlement key at most once (D11-c). The ledger is in-memory per attempt and is
## not persisted (D07); build a fresh ledger for every attempt. A new attempt also yields new
## keys (different attempt_id), so even a shared ledger never blocks a legitimate new attempt.

const STATUS_GRANTED: StringName = &"granted"
const STATUS_DUPLICATE: StringName = &"duplicate"
const STATUS_INVALID_KEY: StringName = &"invalid_key"

var _granted: Dictionary = {}


## Returns STATUS_GRANTED the first time a key is seen, STATUS_DUPLICATE afterwards.
func grant(key: RewardEntitlementKey) -> StringName:
	if key == null or not key.is_valid():
		return STATUS_INVALID_KEY
	var text: String = key.to_string_key()
	if _granted.has(text):
		return STATUS_DUPLICATE
	_granted[text] = true
	return STATUS_GRANTED


func has_granted(key: RewardEntitlementKey) -> bool:
	return key != null and _granted.has(key.to_string_key())


func granted_count() -> int:
	return _granted.size()
