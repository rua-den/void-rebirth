class_name ExpLedger
extends RefCounted
## Once-per-entitlement-key EXP ledger (D11-c): key = (character_id, attempt_id, spawn_id).
## In-memory per attempt and not persisted (D07): a new attempt_id yields new keys, so a retry
## legitimately re-earns. F13 never saves this ledger; the host creates one per run.

var _granted: Dictionary = {}  # String -> true


static func key_of(character_id: StringName, attempt_id: int, spawn_id: StringName) -> String:
	return "%s|%d|%s" % [character_id, attempt_id, spawn_id]


func has(character_id: StringName, attempt_id: int, spawn_id: StringName) -> bool:
	return _granted.has(key_of(character_id, attempt_id, spawn_id))


## True exactly the first time a key is seen; false for a duplicate.
func try_grant(character_id: StringName, attempt_id: int, spawn_id: StringName) -> bool:
	var key: String = key_of(character_id, attempt_id, spawn_id)
	if _granted.has(key):
		return false
	_granted[key] = true
	return true


func size() -> int:
	return _granted.size()
