class_name WaveSchedule
extends RefCounted
## Pure wave schedule builder (D08 composition, D11-c ids, D11-d shuffle). The RNG is injected.


## Ordinary wave `wave` (also the farm cycle composition): grunts + swarmers + brutes
## concatenated, Fisher-Yates shuffled (i from n-1 down to 1, j = randi_range(0, i)), ids
## assigned from the post-shuffle position.
static func build_ordinary(wave: int, cycle: int, rng: RandomNumberGenerator) -> Array[WaveEntry]:
	var counts: Vector3i = WaveFixture.counts(wave)
	var profiles: Array[StringName] = []
	for _i: int in counts.x:
		profiles.append(&"grunt")
	for _i: int in counts.y:
		profiles.append(&"swarmer")
	for _i: int in counts.z:
		profiles.append(&"brute")
	return _finish(profiles, wave, wave, cycle, rng, [])


## Data-composed ordinary wave (Areas 02+, EXT-44): one of each archetype per round in
## `order` until its count is spent. Edges rotate 0..3 by position; `t` stays drawn by the
## spawner. Ids and scaling follow the ordinary rules.
static func build_interleaved(counts: Dictionary, order: Array[StringName], wave: int,
		cycle: int) -> Array[WaveEntry]:
	var entries: Array[WaveEntry] = []
	var left: Dictionary = counts.duplicate()
	var added := true
	while added:
		added = false
		for profile_id: StringName in order:
			if int(left.get(profile_id, 0)) <= 0:
				continue
			left[profile_id] = int(left[profile_id]) - 1
			var entry := WaveEntry.create(SpawnRequest.make_id(wave, cycle, entries.size()), profile_id, wave)
			entry.edge = entries.size() % ArenaDefinition.EDGE_COUNT
			entries.append(entry)
			added = true
	return entries


## Boss wave: boss pinned first at tick 0 (edge 0, t 0.5, unscaled), then the shuffled escort.
static func build_boss(wave: int, rng: RandomNumberGenerator) -> Array[WaveEntry]:
	var boss := WaveEntry.create(StringName("w%dc0boss" % wave), WaveFixture.BOSS_PROFILE, 0)
	boss.edge = WaveFixture.BOSS_EDGE
	boss.t = WaveFixture.BOSS_T
	var profiles: Array[StringName] = []
	for _i: int in WaveFixture.BOSS_ESCORT_COUNT:
		profiles.append(&"grunt")
	return _finish(profiles, wave, WaveFixture.BOSS_ESCORT_SCALE_WAVE, 0, rng, [boss])


## D15-j enrage adds: cap bypassed, unscaled, ids add0..addN-1.
static func build_enrage_adds(wave: int) -> Array[WaveEntry]:
	var adds: Array[WaveEntry] = []
	for index: int in WaveFixture.ENRAGE_ADD_COUNT:
		var entry := WaveEntry.create(StringName("w%dc0add%d" % [wave, index]), WaveFixture.ENRAGE_ADD_PROFILE, 0)
		entry.bypass_cap = true
		adds.append(entry)
	return adds


static func _finish(
	profiles: Array[StringName], wave: int, scale_wave: int, cycle: int, rng: RandomNumberGenerator, head: Array[WaveEntry]
) -> Array[WaveEntry]:
	var i: int = profiles.size() - 1
	while i >= 1:
		var j: int = rng.randi_range(0, i)
		var swap: StringName = profiles[i]
		profiles[i] = profiles[j]
		profiles[j] = swap
		i -= 1
	var entries: Array[WaveEntry] = head.duplicate()
	for index: int in profiles.size():
		entries.append(WaveEntry.create(SpawnRequest.make_id(wave, cycle, index), profiles[index], scale_wave))
	return entries
