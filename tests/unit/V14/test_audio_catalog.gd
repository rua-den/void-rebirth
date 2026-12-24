extends GutTest
## V14 audio files, music transitions and the synth fallback.

var _a: AudioDirector


func before_each() -> void:
	_a = AudioDirector.new()
	_a.bind_player(1, &"warrior")


func after_each() -> void:
	_a.free()


func _run(seconds: float) -> void:
	for i: int in int(ceil(seconds * 10.0)):
		_a.advance(0.1)


func test_every_music_file_loads_and_loops_as_declared() -> void:
	for track: StringName in AudioCatalog.MUSIC:
		var path := AudioCatalog.music_path(track)
		assert_true(ResourceLoader.exists(path), path)
		var stream := AudioCatalog.music_stream(track) as AudioStreamOggVorbis
		assert_not_null(stream, "%s is the file, not the fallback" % track)
		if stream != null:
			assert_eq(stream.loop, bool(AudioCatalog.MUSIC[track]["loop"]), String(track))


func test_missing_file_falls_back_to_the_synth() -> void:
	assert_eq(AudioCatalog.load_or_synth("res://assets/audio/music/none.ogg", &"ambient_menu"), AudioSynth.stream(&"ambient_menu"))
	assert_null(AudioCatalog.music_stream(&"nope"))


func test_menu_area_boss_and_victory_transitions() -> void:
	_a.set_scene_mode(&"menu")
	assert_eq(_a.music_track(), &"menu")
	_a.set_area(&"area_02")
	_a.set_scene_mode(&"combat")
	assert_eq(_a.music_track(), &"area_02")
	_a.set_area(&"area_09")
	assert_eq(_a.music_track(), &"area_01", "unknown area")
	_a.bind_boss(9)
	assert_eq(_a.music_track(), &"boss")
	_a.apply_events(AudioTestRows.rows([AudioTestRows.death(1, 9)]))
	assert_eq(_a.music_track(), &"area_01")
	assert_eq(_a.ambient_state()["stinger"], &"victory")
	_a.clear()
	assert_eq(_a.ambient_state()["stinger"], &"victory", "survives the run boundary")
	_run(13.0)
	assert_eq(_a.ambient_state()["stinger"], &"")


func test_defeat_silences_the_loop_until_clear() -> void:
	_a.set_scene_mode(&"combat")
	_a.bind_boss(9)
	_a.apply_events(AudioTestRows.rows([AudioTestRows.death(1, 1)]))
	assert_eq(_a.music_track(), &"")
	assert_eq(_a.ambient_state()["stinger"], &"defeat")
	_run(1.2)
	assert_eq(_a.ambient_state()["combat"], 0.0)
	_a.clear()
	assert_eq(_a.ambient_state()["stinger"], &"")
	assert_eq(_a.music_track(), &"area_01")
