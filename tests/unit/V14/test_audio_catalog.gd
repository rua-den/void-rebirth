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
	_a.set_area(&"area_06")
	assert_eq(_a.music_track(), &"area_03", "later areas reuse the three tracks")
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


func test_every_sfx_file_loads_and_fallback_sounds_exist() -> void:
	for cue: StringName in AudioCatalog.SFX:
		assert_not_null(AudioSynth.stream(AudioCatalog.SFX[cue]["synth"]), "%s fallback" % cue)
		for index: int in int(AudioCatalog.SFX[cue]["variants"]):
			var path := AudioCatalog.sfx_path(cue, index)
			assert_true(ResourceLoader.exists(path), path)
	for cue: StringName in AudioCatalog.SKILL_CUES.values() + AudioCatalog.FAMILY_CUES.values():
		assert_true(AudioCatalog.SFX.has(cue), String(cue))


func _skill_row(event_id: int, action: StringName, actor: int = 1) -> Dictionary:
	return {"type": SimEvent.ACTION_STARTED, "generation": 1, "attempt_id": 1, "character_id": &"c1",
		"event_id": event_id, "actor_id": actor, "action_def_id": action}


func test_skill_casts_play_once_for_the_player_only() -> void:
	assert_true(_a.apply_action(_skill_row(1, &"warrior_whirl")))
	assert_false(_a.apply_action(_skill_row(1, &"warrior_whirl")), "duplicate")
	assert_false(_a.apply_action(_skill_row(2, &"warrior_whirl", 2)), "not the player")
	assert_false(_a.apply_action(_skill_row(3, &"normal_attack")))
	_a.set_presentation_clock(true, 1)
	assert_false(_a.apply_action(_skill_row(4, &"warrior_war_cry")))
	assert_eq(_a.live_cues(), [&"whirl"] as Array[StringName])
	assert_true(_a.play_ui(&"rare"))


func test_weapon_families_and_heavy_hits() -> void:
	var items: Array = []
	var cases: Array = [[&"gloves", &"", false], [&"dagger", &"", false], [&"slingshot", &"", false],
		[&"sword", &"warrior_earthsplitter", false], [&"wand", &"", true]]
	for index: int in cases.size():
		var row := AudioTestRows.hit(10 + index, 1, 2)
		row.merge({"typed": true, "origin_family_id": cases[index][0], "action_def_id": cases[index][1],
			"killed": cases[index][2]}, true)
		items.append(row)
		_a.apply_events(AudioTestRows.rows([row]))
		_a.advance(0.1)
		_a.advance(0.1)
	var cues: Array[StringName] = []
	for request: Dictionary in _a.recent_requests():
		cues.append(request["cue"])
	assert_eq(cues, [&"punch", &"dagger_stab", &"slingshot", &"heavy_hit", &"mage_bolt"] as Array[StringName],
		"A killing Wand hit keeps its weapon sound.")


func test_full_of_skills_stays_under_the_voice_cap() -> void:
	_a.set_presentation_clock(false, 4)
	for index: int in 40:
		_a.apply_action(_skill_row(100 + index, &"warrior_seismic_ring"))
	assert_lte(_a.live_voices(), _a.voice_cap())


func test_every_live_class_action_has_a_cast_recording() -> void:
	var fresh: Dictionary = {}
	for id: StringName in V101SkillCombatCatalog.DEFINITIONS:
		if V101SkillCombatCatalog.definition(id)["type"] != V101SkillCombatCatalog.ACTION:
			continue
		assert_true(AudioCatalog.SKILL_CUES.has(id), id)
		var cue: StringName = AudioCatalog.SKILL_CUES.get(id, &"")
		assert_true(AudioCatalog.SFX.has(cue), id)
		if String(id).get_slice("_", 0) in ["archer", "wizard", "assassin"]:
			var digest := FileAccess.get_sha256(AudioCatalog.sfx_path(cue, 0))
			assert_false(digest.is_empty(), id)
			assert_false(fresh.has(digest), id)
			fresh[digest] = id
	assert_eq(fresh.size(), 15)


func test_burn_is_silent_and_crit_is_rate_limited() -> void:
	var row := AudioTestRows.hit(1, 1, 2)
	row.merge({"typed": true, "burn_pulse": true, "critical": false}, true)
	_a.apply_events(AudioTestRows.rows([row]))
	assert_true(_a.recent_requests().is_empty())
	for index: int in 3:
		row = AudioTestRows.hit(index + 2, 1, 2)
		row.merge({"typed": true, "critical": true}, true)
		_a.apply_events(AudioTestRows.rows([row]))
		if index == 1:
			_run(0.2)
	var count := 0
	for request: Dictionary in _a.recent_requests():
		if request.cue == &"crit":
			count += 1
	assert_eq(count, 2)


func test_streak_milestones_rise_in_pitch() -> void:
	assert_false(_a.play_streak(5))
	var previous := 0.0
	for milestone: int in [10, 25, 50, 100]:
		assert_true(_a.play_streak(milestone))
		var last: Dictionary = _a.recent_requests().back()
		assert_eq(last.cue, &"streak")
		assert_gt(float(last.pitch), previous)
		previous = last.pitch
