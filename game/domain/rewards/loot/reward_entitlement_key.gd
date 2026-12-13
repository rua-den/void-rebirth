class_name RewardEntitlementKey
extends RefCounted
## D11-c entitlement key (character_id, attempt_id, spawn_id).

var character_id: StringName = &""
var attempt_id: int = 0
var spawn_id: StringName = &""


static func create(p_character: StringName, p_attempt: int, p_spawn: StringName) -> RewardEntitlementKey:
	var key := RewardEntitlementKey.new()
	key.character_id = p_character
	key.attempt_id = p_attempt
	key.spawn_id = p_spawn
	return key


func is_valid() -> bool:
	return character_id != &"" and spawn_id != &"" and attempt_id >= 1


func to_string_key() -> String:
	return "%s|%d|%s" % [character_id, attempt_id, spawn_id]
