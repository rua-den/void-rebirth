extends RefCounted
## EXT-60 test helpers: the v4 world block as tests seed it, and the v2 wire shape
## of a v4 graph so that legacy normalization oracles keep using v2 upgrade inputs.


static func cleared_world(next_wave: int = 30) -> Dictionary:
	var world := WorldProgressionState.initial_wire()
	world["area_unlocks"] = ["area_01", "area_02"]
	world["areas"]["area_01"] = {"next_wave": next_wave, "cleared": true, "boss_clears": 1}
	world["foundation_complete"] = true
	return world


static func from_v4(profile: Dictionary) -> Dictionary:
	var old := profile.duplicate(true)
	old["save_version"] = 2

	old.erase("offline_clock")
	for owner_row: Dictionary in old.characters.values():
		owner_row.erase("economy")
		owner_row.erase("offline")
		owner_row.erase("rift")
	for record: Dictionary in old["item_instances"].values():
		for key: String in V101ItemWireCodec.GEAR_FIELDS:
			record.erase(key)
	old["settings"].erase("loop_schema")
	for row: Dictionary in old["characters"].values():
		row.erase("loop")
		row.erase("collection")
		row.erase("known_capstones")
		var world: Dictionary = row["world_progress"]
		row["world_progress"] = {"next_wave": world["areas"]["area_01"]["next_wave"],
			"conquest_complete": world["foundation_complete"], "area_unlocks": world["area_unlocks"]}
	return old
