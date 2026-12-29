extends GutTest
const PlaytestTrace = preload("res://game/presentation/telemetry/playtest_trace.gd")
## P0-WP11: presentation-only warm-up and coalescing seams. No simulation object is touched.


func before_each() -> void:
	PlaytestTrace.flush()


func test_trace_rows_in_one_frame_cost_a_single_print() -> void:
	var before := PlaytestTrace.print_calls()
	for i in 10:
		PlaytestTrace.event("wp11_probe", {"i": i})
	assert_eq(PlaytestTrace.queued_rows(), 10, "rows are queued, not printed per event")
	assert_eq(PlaytestTrace.print_calls(), before)
	await get_tree().process_frame
	assert_eq(PlaytestTrace.queued_rows(), 0, "frame end drains the queue")
	assert_eq(PlaytestTrace.print_calls(), before + 1, "exactly one print for the whole frame")


func test_trace_queue_is_capped_and_explicit_flush_is_idempotent() -> void:
	var before := PlaytestTrace.print_calls()
	for i in PlaytestTrace.FLUSH_ROWS:
		PlaytestTrace.event("wp11_cap", {"i": i})
	assert_eq(PlaytestTrace.queued_rows(), 0, "the cap flushes immediately")
	assert_eq(PlaytestTrace.print_calls(), before + 1)
	PlaytestTrace.flush()
	PlaytestTrace.flush()
	assert_eq(PlaytestTrace.print_calls(), before + 1, "flushing an empty queue prints nothing")


func test_trace_row_format_is_unchanged() -> void:
	PlaytestTrace.event("wp11_format", {"k": 1})
	assert_eq(PlaytestTrace.queued_rows(), 1)
	PlaytestTrace.flush()
	assert_eq(PlaytestTrace.queued_rows(), 0)


func test_audio_prewarm_happens_once_and_covers_every_sound() -> void:
	AudioSynth.prewarm()
	assert_eq(AudioSynth.prewarm(), 0, "a second pre-warm renders nothing")
	for sound: StringName in AudioSynth.NAMES:
		var first := AudioSynth.stream(sound)
		assert_not_null(first, str(sound))
		assert_same(AudioSynth.stream(sound), first, "cached instance is reused: " + str(sound))


func test_shareable_sessions_are_unique_and_exclude_raw_input_and_text() -> void:
	var folder := "user://trace_fixture"
	var first := PlaytestTrace.start_session(folder)
	assert_false(first.is_empty())
	PlaytestTrace.event("click", {"text": "private"})
	PlaytestTrace.event("key", {"key": "Q"})
	PlaytestTrace.event("wave", {"area": "area_02", "wave": 16, "path": "private"})
	PlaytestTrace.event("summary", {"avg_fps": 59.9, "hitches": 2, "text": "private"})
	PlaytestTrace.finish_session()
	var second := PlaytestTrace.start_session(folder)
	assert_ne(second, first)
	PlaytestTrace.finish_session()
	var content := FileAccess.get_file_as_string(first)
	assert_false(content.contains("private"))
	var rows := content.split("\n", false)
	assert_eq(rows.size(), 3)
	assert_eq(JSON.parse_string(rows[0])["wave"], 16.0)
	assert_eq(JSON.parse_string(rows[1])["hitches"], 2.0)
	assert_eq(JSON.parse_string(rows[2])["kind"], "end")
	for path: String in [first, second]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
