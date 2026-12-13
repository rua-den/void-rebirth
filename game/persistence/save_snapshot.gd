class_name SaveSnapshot
extends RefCounted
## Detached, JSON-safe whole-profile snapshot. Application builds this only at D07
## checkpoint boundaries (step boundary for simulation checkpoints).

var data: Dictionary = {}


static func create(profile: Dictionary) -> SaveSnapshot:
	var snapshot := SaveSnapshot.new()
	snapshot.data = profile.duplicate(true)
	return snapshot


func duplicate_data() -> Dictionary:
	return data.duplicate(true)
