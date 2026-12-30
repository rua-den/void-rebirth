extends GutTest

const Offline = preload("res://game/application/composition/v101_offline.gd")
const Summary = preload("res://game/presentation/screens/menu/away_summary.gd")
const Widgets = preload("res://game/presentation/ui/shared/ui_widgets.gd")
const DIR := "user://saves_v101/offline_w17_test/"
const ANCHOR := 1700000000
var _now := ANCHOR
var _time := Offline.new()


func before_each() -> void:
	_now = ANCHOR
	_time = Offline.new()
	_time.utc_now = func(): return _now
	_time.uptime = func(): return (_now - ANCHOR) * 1000


func _profile() -> Dictionary:
	var row := V101ProfileSaveCodec.new_character("char_1", 7)
	row.world_progress.areas.area_01.merge({"cleared": true, "boss_clears": 1, "next_wave": 30}, true)
	for index: int in 5:
		Offline.record(row.offline, "area_01", [16092, 92, 21], 2580)
	var data := {"characters": {"char_1": row}, "last_character_id": "char_1", "offline_clock": Offline.initial_clock()}
	_now = ANCHOR
	_time.stamp(data, false)
	return data


func test_uninterrupted_cycle_excludes_non_drop_credit_and_requires_played_rest() -> void:
	var row: Dictionary = _profile().characters.char_1
	row.offline = Offline.initial()
	assert_false(_time.start(row, "area_01", 1, 1, 0, false))
	for cycle: int in range(1, 6):
		_time.credit({"exp": 16092, "wallet_credit": {"gold": 92, "cogs": 21}, "filtered_id": "extra"})
		_time.complete(1, cycle, (cycle - 1) * 2580 + 2400)
		assert_true(_time.start(row, "area_01", 1, cycle + 1, cycle * 2580, false))
		assert_eq(Offline.best(row.offline).count, cycle)
	assert_eq(Offline.best(row.offline).rates, [6237, 35, 8])
	assert_eq(row.offline.source, "area_01")
	_time.complete(1, 6, 13000)
	assert_false(_time.start(row, "area_01", 1, 7, 13179, false))
	_time.complete(1, 7, 15000)
	assert_false(_time.start(row, "area_01", 2, 7, 15180, true))
	assert_false(_time.start(row, "area_01", 2, 8, 18000, false))
	assert_true(Offline.valid(row.offline, row.world_progress))
	assert_false(Offline.record(row.offline, "area_01", [1, 1, 1], 0))


func test_area_windows_rates_tie_break_and_validation() -> void:
	var data := Offline.initial()
	for i: int in 5:
		Offline.record(data, "area_02", [100, 60, 1], 1000)
		Offline.record(data, "area_01", [100, 5, 50], 1000)
	assert_eq(data.source, "area_01")
	assert_eq(Offline.best(data).rates, [100, 5, 50])
	for value: int in [9999, 102, 101]:
		Offline.record(data, "area_02", [value, 20, 3], 1000)
	assert_eq(Offline.best(data).rates, [101, 20, 3])
	assert_eq(data.windows.area_02.size(), 5)
	assert_true(Offline.valid(data))
	assert_false(Offline.valid(data, _profile().characters.char_1.world_progress))
	data.source = "area_01"
	assert_false(Offline.valid(data))
	data.source = "area_02"
	data.windows.area_02[0][1] = -1
	assert_false(Offline.valid(data))


func test_elapsed_boundaries_receipt_and_rollback() -> void:
	# Literal independent oracles: [observed, credited, XP hundredths, Gold, Cogs].
	for sample: Array in [[59, 0, 0, 0, 0], [60, 60, 11226, 63, 14],
			[3600, 3600, 673596, 3780, 864], [14399, 14399, 2694196, 15118, 3455],
			[14400, 14400, 2694384, 15120, 3456], [14401, 14400, 2694384, 15120, 3456],
			[259200, 14400, 2694384, 15120, 3456]]:
		var seconds: int = sample[0]
		var candidate := _profile()
		_now += seconds
		var result := _time.settle(candidate, ValidationResult.new())
		assert_eq(candidate.offline_clock.max_seen_utc, _now)
		assert_true(Offline.valid_clock(candidate.offline_clock))
		assert_true(candidate.offline_clock.active)
		if seconds < 60:
			assert_eq(result, {})
			assert_eq(candidate.offline_clock.last_grant_id, "")
			continue
		assert_eq([result.seconds, result.xp, result.gold, result.cogs], sample.slice(1), str(seconds))
		assert_eq(result.area, "area_01")
		assert_eq(candidate.offline_clock.last_grant_id, "offline|1700000000")
		assert_eq(candidate.characters.char_1.mastery_by_family, {})
		assert_eq(candidate.characters.char_1.economy.kills, {})
		_now += 3600
		assert_eq(_time.settle(candidate, ValidationResult.new()), {})
	var rollback := _profile()
	_now -= 301
	assert_has(_time.settle(rollback, ValidationResult.new()), "warning")
	assert_eq(rollback.offline_clock.max_seen_utc, ANCHOR)
	_time.stamp(rollback, false)
	_now = ANCHOR + 60
	assert_eq(_time.settle(rollback, ValidationResult.new()).xp, 11226)
	var missing := _profile()
	missing.last_character_id = ""
	_now += 1800
	assert_eq(_time.settle(missing, ValidationResult.new()), {})
	assert_true(missing.offline_clock.active)
	var changed := _profile()
	_time.suspended_ms = 0
	_time.uptime = func(): return 1
	_now += 1200
	assert_has(_time.settle(changed, ValidationResult.new()), "warning")


func test_rank_cap_wallet_overflow_and_recipient() -> void:
	var data := _profile()
	data.characters.char_2 = V101ProfileSaveCodec.new_character("char_2", 17)
	var untouched: Dictionary = data.characters.char_2.duplicate(true)
	var row: Dictionary = data.characters.char_1
	row.level = 30
	row.earned_attribute_points = AttributeAllocation.earned_for(30, &"base")
	row.unspent_attribute_points = row.earned_attribute_points
	row.exp_reserve = SaveWireNumbers.MAX_SAFE_INTEGER - 2
	row.wallet.gold = str(SaveWireNumbers.MAX_SAFE_INTEGER - 1)
	_now += 60
	var report := _time.settle(data, ValidationResult.new())
	assert_eq(report.xp, 2)
	assert_eq(report.gold, 1)
	assert_eq(report.overflow, {"xp": 11224, "gold": 62, "cogs": 0})
	assert_eq(row.exp_reserve, SaveWireNumbers.MAX_SAFE_INTEGER)
	assert_eq(row.exp, 0)
	assert_eq(data.characters.char_2, untouched)
	assert_eq(data.offline_clock.recipient, "char_1")


func test_failed_replacement_preserves_anchor_and_allows_one_retry() -> void:
	var catalog := V101W1BattleContent.item_catalog()
	var diag := ValidationResult.new()
	var store := ProfileSaveStore.create_v101(catalog, diag, DIR)
	var runtime := V101ProfileRuntime.create(store, catalog, diag)
	assert_true(runtime.initialize(7).has_profile())
	var staged := runtime.snapshot()
	var row: Dictionary = staged.characters.char_1
	var sample := _profile()
	row.world_progress = sample.characters.char_1.world_progress
	row.offline = sample.characters.char_1.offline
	staged.offline_clock = sample.offline_clock
	var saved := store.save_snapshot(SaveSnapshot.create(staged))
	assert_true(saved.succeeded(), saved.diagnostics.summary())
	runtime = V101ProfileRuntime.create(store, catalog, diag)
	assert_true(runtime.initialize(7).has_profile())
	runtime.offline = _time
	_now += 60
	var rev := runtime.revision()
	store.fault_hook = func(phase: String): return phase == "after_temp_verify"
	assert_false(runtime.settle_away(rev, ValidationResult.new()))
	assert_eq(runtime.snapshot(), staged)
	assert_eq(store.load_snapshot().snapshot.duplicate_data(), staged)
	assert_eq(_time.summary, {})
	store.fault_hook = Callable()
	assert_true(runtime.settle_away(rev, diag), diag.summary())
	assert_eq(_time.summary.xp, 11226)
	assert_false(runtime.settle_away(rev, ValidationResult.new()))
	assert_eq(store.load_snapshot().snapshot.duplicate_data(), runtime.snapshot())
	assert_true(runtime.close_away().succeeded())
	assert_false(runtime.snapshot().offline_clock.active)
	for file: String in DirAccess.get_files_at(DIR):
		DirAccess.remove_absolute(DIR + file)
	DirAccess.remove_absolute(DIR)


func test_away_report_fits_both_viewports() -> void:
	var data := _profile()
	_now += 3600
	var report := _time.settle(data, ValidationResult.new())
	for size: Vector2i in [Vector2i(1280, 720), Vector2i(1920, 1080)]:
		var viewport := SubViewport.new()
		viewport.size = size
		viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		add_child_autofree(viewport)
		var summary := Summary.new()
		viewport.add_child(summary)
		summary.setup(report, Widgets.new(), func(): pass)
		await wait_process_frames(4)
		var button := summary.find_child("CloseAway", true, false) as Button
		assert_same(viewport.gui_get_focus_owner(), button)
		assert_true(Rect2(Vector2.ZERO, Vector2(size)).encloses(button.get_global_rect()))
		assert_string_contains(summary.find_child("Away_xp", true, false).text, "6735.96")
		button.pressed.emit()
		assert_true(summary.is_queued_for_deletion())
