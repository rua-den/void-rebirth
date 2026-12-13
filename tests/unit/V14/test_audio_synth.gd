extends GutTest
## V14 AudioSynth: deterministic, original, well-formed procedural sounds.

func test_every_sound_is_finite_unclipped_quiet_and_dc_free() -> void:
	for sound: StringName in AudioSynth.NAMES:
		var samples: PackedFloat32Array = AudioSynth.render(sound)
		var rate: int = AudioSynth.rate_of(sound)
		var r: Dictionary = AudioSynth.analyze(samples, rate, AudioSynth.is_loop(sound))
		assert_true(r["finite"], "%s finite" % sound)
		assert_gt(int(r["samples"]), 0, "%s not empty" % sound)
		assert_lte(float(r["peak_dbfs"]), -3.0, "%s peak <= -3 dBFS" % sound)
		assert_eq(int(r["clipped"]), 0, "%s no clipping" % sound)
		assert_lt(absf(float(r["dc"])), 0.005, "%s DC" % sound)
		assert_lt(float(r["duration"]), 10.0, "%s duration" % sound)


func test_non_loop_sounds_start_and_end_at_silence() -> void:
	for sound: StringName in AudioSynth.NAMES:
		if AudioSynth.is_loop(sound):
			continue
		var r: Dictionary = AudioSynth.analyze(AudioSynth.render(sound), AudioSynth.RATE, false)
		assert_lt(float(r["first"]), 0.01, "%s start click" % sound)
		assert_lt(float(r["last"]), 0.01, "%s end click" % sound)


func test_loops_wrap_without_a_larger_step_than_the_body() -> void:
	for sound: StringName in AudioSynth.LOOPS:
		var r: Dictionary = AudioSynth.analyze(AudioSynth.render(sound), AudioSynth.AMBIENT_RATE, true)
		assert_lte(float(r["wrap_step"]), float(r["max_step"]), "%s seam" % sound)
		var wav: AudioStreamWAV = AudioSynth.make_stream(sound)
		assert_eq(wav.loop_mode, AudioStreamWAV.LOOP_FORWARD)
		assert_eq(wav.loop_end, int(r["samples"]))


func test_rendering_is_deterministic() -> void:
	for sound: StringName in [&"sword_slash", &"claw", &"boss_enrage", &"ambient_combat"]:
		assert_eq(AudioSynth.render(sound), AudioSynth.render(sound), "%s identical" % sound)


func test_sounds_are_distinct_from_each_other() -> void:
	var a: PackedFloat32Array = AudioSynth.render(&"sword_slash")
	var b: PackedFloat32Array = AudioSynth.render(&"mage_bolt")
	assert_ne(a.size(), b.size())
	assert_ne(AudioSynth.render(&"enemy_death").size(), AudioSynth.render(&"boss_death").size())


func test_stream_is_16_bit_mono_with_matching_length_and_unknown_is_null() -> void:
	var wav: AudioStreamWAV = AudioSynth.stream(&"exp_chime")
	assert_eq(wav.format, AudioStreamWAV.FORMAT_16_BITS)
	assert_false(wav.stereo)
	assert_eq(wav.data.size(), AudioSynth.render(&"exp_chime").size() * 2)
	assert_almost_eq(wav.get_length(), 0.35, 0.01)
	assert_null(AudioSynth.stream(&"nope"))
	assert_eq(AudioSynth.render(&"nope").size(), 0)
