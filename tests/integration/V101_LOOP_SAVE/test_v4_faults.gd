extends "res://tests/integration/V101_LOOP_SAVE/loop_save_case.gd"
## Fault injection at every write step: reopen yields the old or the new state, never a mix.

const PRECOMMIT: Array[String] = ["after_temp_write", "after_temp_verify", "after_primary_to_backup"]


func _next(profile: Dictionary) -> Dictionary:
	var next := profile.duplicate(true)
	next["characters"]["char_1"]["loop"]["director"]["death_streak"] = 2
	next["characters"]["char_1"]["collection"]["milestones"] = ["ms.level.10"]
	return next


func _fault_round(seed_bytes: String, async: bool) -> void:
	var phases: Array[String] = PRECOMMIT.duplicate()
	phases.append("after_temp_to_primary")
	for phase: String in phases:
		before_each()
		_write("profile.json", seed_bytes)
		var store := _store()
		var old := store.load_snapshot().snapshot.duplicate_data()
		var next := _next(old)
		store.fault_hook = func(at: String) -> bool: return at == phase
		var succeeded := false
		if async:
			var handle := store.begin_async_checkpoint(SaveSnapshot.create(next))
			handle.wait()
			succeeded = handle.is_committed()
		else:
			succeeded = store.save_snapshot(SaveSnapshot.create(next)).succeeded()
		var committed := phase == "after_temp_to_primary"
		assert_eq(succeeded, committed, phase)
		var reopened := _store().load_snapshot()
		assert_true(reopened.has_profile(), phase + ": " + reopened.diagnostics.summary())
		assert_eq(reopened.snapshot.duplicate_data(), next if committed else old, phase)
		var kept := "profile.json" if _read("profile.json") == seed_bytes else "profile.json.bak"
		assert_eq(_read(kept), seed_bytes, phase + ": previous bytes retained")


func test_upgrading_write_faults() -> void:
	_fault_round(_fixture("v2_pack_stash"), false)
	_fault_round(_fixture("v2_pack_stash"), true)


func test_v4_write_faults() -> void:
	_fault_round(JSON.stringify(_populated(), "\t", false), false)
	_fault_round(JSON.stringify(_populated(), "\t", false), true)


func test_quarantine_step_faults_keep_every_byte() -> void:
	var partial := _populated()
	partial["characters"]["char_1"].erase("collection")
	var bad := JSON.stringify(partial)
	for phase: String in ["before_candidate_quarantine", "before_primary_quarantine", "after_primary_quarantine"]:
		before_each()
		_write("profile.json", bad)
		_write("profile.json.bak", _fixture("v2_mid_run"))
		var store := _store()
		store.fault_hook = func(at: String) -> bool: return at == phase
		var loaded := store.load_snapshot()
		assert_eq(loaded.status, SaveLoadResult.STATUS_RECOVERED_BACKUP, phase)
		if phase != "before_candidate_quarantine":
			_write("profile.json", bad)
			store = _store()
			store.fault_hook = func(at: String) -> bool: return at == phase
			assert_false(store.save_snapshot(SaveSnapshot.create(_upgraded("v2_mid_run"))).succeeded(), phase)
		var kept: Array = Array(DirAccess.get_files_at(DIRECTORY)).map(func(file: String) -> String: return _read(file))
		assert_has(kept, bad, phase)
		assert_has(kept, _fixture("v2_mid_run"), phase)
