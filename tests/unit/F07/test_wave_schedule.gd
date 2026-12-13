extends GutTest
## F07-T02: wave composition totals, deterministic shuffle, ids, boss pinning, adds.


func _rng(seed_value: int) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	return rng


func _count(entries: Array[WaveEntry], profile: StringName) -> int:
	var n: int = 0
	for entry: WaveEntry in entries:
		if entry.profile_id == profile:
			n += 1
	return n


func test_totals_w1_w10_w29() -> void:
	var w1: Array[WaveEntry] = WaveSchedule.build_ordinary(1, 0, _rng(1))
	assert_eq(w1.size(), 3)
	var w10: Array[WaveEntry] = WaveSchedule.build_ordinary(10, 0, _rng(1))
	assert_eq(_count(w10, &"grunt"), 8)
	assert_eq(_count(w10, &"swarmer"), 4)
	assert_eq(_count(w10, &"brute"), 1)
	assert_eq(w10.size(), 13)
	var w29: Array[WaveEntry] = WaveSchedule.build_ordinary(29, 0, _rng(1))
	assert_eq([_count(w29, &"grunt"), _count(w29, &"swarmer"), _count(w29, &"brute")], [17, 13, 5])
	assert_eq(w29.size(), 35)


func test_composition_thresholds() -> void:
	assert_eq(WaveFixture.counts(3), Vector3i(4, 0, 0))
	assert_eq(WaveFixture.counts(4), Vector3i(5, 1, 0))
	assert_eq(WaveFixture.counts(7), Vector3i(6, 2, 0))
	assert_eq(WaveFixture.counts(8), Vector3i(7, 3, 1))
	assert_eq(WaveFixture.counts(13), Vector3i(9, 5, 2))


func test_shuffle_deterministic_per_seed_and_ids_follow_position() -> void:
	var a: Array[WaveEntry] = WaveSchedule.build_ordinary(10, 0, _rng(77))
	var b: Array[WaveEntry] = WaveSchedule.build_ordinary(10, 0, _rng(77))
	var c: Array[WaveEntry] = WaveSchedule.build_ordinary(10, 0, _rng(78))
	var same_ab: bool = true
	var same_ac: bool = true
	for index: int in a.size():
		same_ab = same_ab and a[index].profile_id == b[index].profile_id
		same_ac = same_ac and a[index].profile_id == c[index].profile_id
		assert_eq(a[index].spawn_id, SpawnRequest.make_id(10, 0, index))
	assert_true(same_ab)
	assert_false(same_ac, "different seed shuffles differently")


func test_farm_cycle_ids_carry_cycle() -> void:
	var entries: Array[WaveEntry] = WaveSchedule.build_ordinary(20, 3, _rng(1))
	assert_eq(entries[0].spawn_id, &"w20c3s0")


func test_boss_schedule_pinned_first_with_escort() -> void:
	var entries: Array[WaveEntry] = WaveSchedule.build_boss(30, _rng(5))
	assert_eq(entries.size(), 7)
	assert_eq(entries[0].spawn_id, &"w30c0boss")
	assert_eq(entries[0].profile_id, &"hollow_warden")
	assert_eq([entries[0].edge, entries[0].t], [0, 0.5])
	assert_eq(ArenaDefinition.fixture().edge_position(0, 0.5), Vector2(0.0, -330.0))
	assert_eq(entries[1].scale_wave, 29)
	assert_eq(_count(entries, &"grunt"), 6)


func test_enrage_adds_bypass_cap_ids() -> void:
	var adds: Array[WaveEntry] = WaveSchedule.build_enrage_adds(30)
	assert_eq(adds.size(), 4)
	for index: int in 4:
		assert_eq(adds[index].spawn_id, StringName("w30c0add%d" % index))
		assert_true(adds[index].bypass_cap)
		assert_eq(adds[index].profile_id, &"swarmer")
