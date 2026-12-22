extends GutTest
## Shared fixtures for the v4 save suite. The JSON files under fixtures/ are
## synthetic QA profiles (mockup data) written by the v2 codec at base 5e6cd176.

const DIRECTORY := "user://saves_v101/test_loop_save/"
const FIXTURES := "res://tests/integration/V101_LOOP_SAVE/fixtures/"
const NAMES: Array[String] = ["v2_fresh", "v2_mid_run", "v2_warden_cleared", "v2_rank1_ready", "v2_pack_stash",
	"v2_before_warden"]


func before_each() -> void:
	DirAccess.make_dir_recursive_absolute(DIRECTORY)
	for file: String in DirAccess.get_files_at(DIRECTORY):
		DirAccess.remove_absolute(DIRECTORY + file)


func after_each() -> void:
	before_each()
	DirAccess.remove_absolute(DIRECTORY)


func _catalog() -> Dictionary:
	var diag := ValidationResult.new()
	var catalog := V101W2PlaytestPolicy.create_reward_kit(diag).catalog(diag)
	assert_true(diag.is_valid(), diag.summary())
	return catalog


func _store() -> ProfileSaveStore:
	var diag := ValidationResult.new()
	var store := ProfileSaveStore.create_v101(_catalog(), diag, DIRECTORY)
	assert_true(diag.is_valid(), diag.summary())
	return store


func _fixture(name: String) -> String:
	return FileAccess.get_file_as_string(FIXTURES + name + ".json")


func _raw(name: String) -> Dictionary:
	return SaveWireNumbers.normalize(JSON.parse_string(_fixture(name)))


func _write(file: String, text: String) -> void:
	var handle := FileAccess.open(DIRECTORY + file, FileAccess.WRITE)
	handle.store_string(text)
	handle.close()


func _read(file: String) -> String:
	return FileAccess.get_file_as_string(DIRECTORY + file)


func _upgraded(name: String) -> Dictionary:
	var decoded := V101ProfileSaveCodec.decode(_fixture(name), _catalog())
	assert_true(decoded.diagnostics.is_valid(), name + ": " + decoded.diagnostics.summary())
	return decoded.data


## A v4 graph with every P1 block populated.
func _populated() -> Dictionary:
	var profile := _upgraded("v2_pack_stash")
	var row: Dictionary = profile["characters"]["char_1"]
	row["loop"] = {"director": {"settings": {"auto_advance": false, "auto_retry": false, "retry_limit": 5,
				"fallback_mode": "stay_menu", "resume_on_launch": true},
			"last_state": "FARM", "last_area": "area_01", "death_streak": 99},
		"bounties": {"serial": 9, "active": [
				_bounty(7, "hunt_archetype", {"archetype": "grunt", "count": 40}, 12, 40, "active"),
				_bounty(8, "unbroken", {}, 5, 5, "complete"),
				_bounty(9, "salvager", {"count": 3}, 0, 3, "active")],
			"claimed_ids": ["bty_1", "bty_2"], "claimed_total": 6, "chest_serial": 6,
			"chest_queue": [{"chest_id": "chest_1", "band": 1, "source": "bounty"},
				{"chest_id": "chest_2", "band": 2, "source": "milestone"}],
			"pending_chests": 1, "last_rerolled_id": "elite_hunter"}}
	row["collection"] = {"milestones": ["ms.area_clear.area_01", "ms.level.10", "ms.mastery.dagger.8"]}
	return profile


func _bounty(serial: int, template: String, params: Dictionary, progress: int, target: int,
		state: String) -> Dictionary:
	return {"bounty_id": "bty_%d" % serial, "template": template, "area": "area_01", "params": params,
		"progress": progress, "target": target, "state": state, "reward": {"gold": 150, "cogs": 30}}
