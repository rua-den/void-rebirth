extends GutTest
## V14 AudioDirector. Logic is inspected through voices/requests; no playing device is needed.

var _a: AudioDirector


func before_each() -> void:
	_a = AudioDirector.new()
	_a.bind_player(1, &"warrior")


func after_each() -> void:
	_a.free()


func _cues() -> Array[StringName]:
	var out: Array[StringName] = []
	for r: Dictionary in _a.recent_requests():
		out.append(r["cue"])
	return out


func test_warrior_mage_enemy_and_boss_routes_are_distinct() -> void:
	_a.bind_boss(9)
	_a.apply_events(AudioTestRows.rows([AudioTestRows.hit(1, 1, 2)]))
	_a.bind_player(1, &"mage")
	_a.apply_events(AudioTestRows.rows([AudioTestRows.hit(2, 1, 2)]))
	_a.apply_events(AudioTestRows.rows([AudioTestRows.hit(3, 2, 3)]))
	_a.apply_events(AudioTestRows.rows([AudioTestRows.hit(4, 2, 1)]))
	_a.apply_events(AudioTestRows.rows([AudioTestRows.hit(5, 9, 3)]))
	assert_eq(_cues(), [&"sword_slash", &"mage_bolt", &"claw", &"claw", &"player_hurt", &"claw"] as Array[StringName])
	var boss: Dictionary = _a.recent_requests()[5]
	var grunt: Dictionary = _a.recent_requests()[2]
	assert_lt(float(boss["pitch"]), float(grunt["pitch"]), "boss claw is lower")
	assert_gt(float(boss["db"]), float(grunt["db"]), "boss claw is louder")


func test_unbound_player_uses_neutral_hit_and_deaths_route_by_role() -> void:
	var neutral := AudioDirector.new()
	neutral.apply_events(AudioTestRows.rows([AudioTestRows.hit(1, 1, 2)]))
	assert_eq(neutral.recent_requests()[0]["cue"], &"hit_soft")
	neutral.free()
	_a.bind_boss(9)
	_a.apply_events(AudioTestRows.rows([AudioTestRows.death(1, 2), AudioTestRows.death(2, 9), AudioTestRows.death(3, 1)]))
	assert_eq(_cues(), [&"enemy_death", &"boss_death", &"player_down"] as Array[StringName])


func test_duplicates_malformed_and_foreign_rows_make_no_sound_until_clear() -> void:
	var row: Dictionary = AudioTestRows.hit(7, 1, 2)
	assert_eq(_a.apply_events(AudioTestRows.rows([row])), 1)
	assert_eq(_a.apply_events(AudioTestRows.rows([row, row])), 0)
	assert_eq(_a.stats()["duplicates"], 2)
	assert_eq(_a.stats()["played"], 1)
	assert_eq(_a.apply_events(AudioTestRows.rows([{"type": SimEvent.ATTACK_HIT, "event_id": 1}, {"type": &"other"}])), 0)
	_a.set_scope(1, &"c1", 1)
	assert_eq(_a.apply_events(AudioTestRows.rows([AudioTestRows.hit(8, 1, 2, 2)])), 0, "foreign attempt")
	_a.clear()
	_a.bind_player(1, &"warrior")
	assert_eq(_a.apply_events(AudioTestRows.rows([row])), 1, "fresh after clear")


func test_scope_change_and_clear_leave_no_old_audio() -> void:
	_a.apply_events(AudioTestRows.rows([AudioTestRows.hit(1, 1, 2), AudioTestRows.hit(2, 1, 3)]))
	assert_eq(_a.live_voices(), 2)
	_a.apply_events(AudioTestRows.rows([AudioTestRows.hit(1, 1, 2, 2)]))
	assert_eq(_a.live_voices(), 1, "new attempt purged the old voices")
	_a.clear()
	assert_eq(_a.live_voices(), 0)
	assert_eq(_a.recent_requests().size(), 0)


func test_rewards_exp_loot_levelup_enrage_and_dedupe() -> void:
	assert_eq(_a.apply_reward(AudioTestRows.reward("s1", 5, "admitted")), 2)
	assert_eq(_cues(), [&"exp_chime", &"loot_chime"] as Array[StringName])
	assert_eq(_a.apply_reward(AudioTestRows.reward("s1", 5, "admitted")), 0, "duplicate spawn")
	_a.advance(0.1)
	assert_eq(_a.apply_reward(AudioTestRows.reward("s2", 5, "rejected")), 1, "rejected loot gives no loot sound")
	assert_eq(_a.apply_reward(AudioTestRows.reward("s3", 0, "none")), 0)
	assert_eq(_a.apply_reward(AudioTestRows.event("level_up", 0, 1, 3)), 1)
	assert_eq(_a.apply_reward(AudioTestRows.event("level_up", 0, 1, 3)), 0)
	assert_eq(_a.apply_reward(AudioTestRows.event("boss_enraged", 4)), 1)
	assert_eq(_a.apply_reward(AudioTestRows.event("boss_enraged", 4)), 0)
	assert_eq(_a.apply_reward({"type": "enemy_reward"}), 0, "missing scope keys")
	assert_eq(_a.apply_reward({"type": "mystery", "attempt_id": 1, "session_generation": 1, "character_id": "c1"}), 0)
	assert_true(_cues().has(&"level_up") and _cues().has(&"boss_enrage"))


func test_exp_chimes_are_coalesced_by_gap() -> void:
	_a.apply_reward(AudioTestRows.reward("a", 1, "none"))
	assert_eq(_a.apply_reward(AudioTestRows.reward("b", 1, "none")), 0)
	assert_eq(_a.stats()["throttled"], 1)
	_a.advance(0.1)
	assert_eq(_a.apply_reward(AudioTestRows.reward("c", 1, "none")), 1)


func test_voice_cap_is_bounded_steals_oldest_and_protects_higher_priority() -> void:
	_a.bind_boss(9)
	_a.apply_events(AudioTestRows.rows([AudioTestRows.death(1, 9)]))
	for i: int in 40:
		_a.apply_events(AudioTestRows.rows([AudioTestRows.hit(100 + i, 1, 2 + i)]))
	assert_lte(_a.live_voices(), AudioDirector.POOL_SIZE)
	assert_true(_a.live_cues().has(&"boss_death"), "high priority outlives a hit flood")
	assert_gt(_a.stats()["stolen"], 0)
	for i: int in 30:
		_a.play_ui(&"click")
	assert_lte(_a.live_voices(), AudioDirector.POOL_SIZE)


func test_voices_expire_with_time() -> void:
	_a.apply_events(AudioTestRows.rows([AudioTestRows.hit(1, 1, 2)]))
	assert_eq(_a.live_voices(), 1)
	for i: int in 10:
		_a.advance(0.1)
	assert_eq(_a.live_voices(), 0)


func test_pause_freezes_voices_and_drops_new_sim_cues_but_ui_still_plays() -> void:
	_a.apply_events(AudioTestRows.rows([AudioTestRows.death(1, 2)]))
	_a.set_presentation_clock(true, 1)
	for i: int in 20:
		_a.advance(0.1)
	assert_eq(_a.live_voices(), 1, "sim voice frozen while paused")
	assert_eq(_a.apply_events(AudioTestRows.rows([AudioTestRows.hit(2, 1, 2)])), 1)
	assert_eq(_a.stats()["paused_drops"], 1)
	assert_eq(_a.stats()["played"], 1)
	assert_eq(_a.apply_reward(AudioTestRows.event("level_up", 0)), 0)
	assert_true(_a.play_ui(&"confirm"))
	for i: int in 10:
		_a.advance(0.1)
	assert_eq(_a.live_voices(), 1, "ui voice expired, frozen sim voice remains")
	_a.set_presentation_clock(false, 1)
	for i: int in 10:
		_a.advance(0.1)
	assert_eq(_a.live_voices(), 0)


func test_fast_speed_is_quieter_capped_and_rate_limited() -> void:
	_a.apply_events(AudioTestRows.rows([AudioTestRows.hit(1, 1, 2)]))
	var normal_db: float = float(_a.recent_requests()[0]["db"])
	_a.clear()
	_a.bind_player(1, &"warrior")
	_a.set_presentation_clock(false, 4)
	assert_eq(_a.voice_cap(), 6)
	var items: Array = []
	for i: int in 50:
		items.append(AudioTestRows.hit(i, 1, 2 + i))
	assert_eq(_a.apply_events(AudioTestRows.rows(items)), 50, "all rows accepted for dedupe")
	assert_lte(_a.stats()["played"], 2, "per-batch cap at 4x")
	assert_lt(float(_a.recent_requests()[0]["db"]), normal_db - 2.0, "4x trim")
	assert_lte(_a.live_voices(), 6)
	_a.set_presentation_clock(false, 1)
	_a.clear()
	_a.bind_player(1, &"warrior")
	_a.apply_events(AudioTestRows.rows(items))
	assert_eq(_a.stats()["played"], 4, "1x per-batch cap")


func test_same_cue_gap_at_fast_speed_uses_the_clock() -> void:
	_a.set_presentation_clock(false, 4)
	_a.apply_events(AudioTestRows.rows([AudioTestRows.hit(1, 1, 2)]))
	_a.apply_events(AudioTestRows.rows([AudioTestRows.hit(2, 1, 2)]))
	assert_eq(_a.stats()["played"], 1)
	assert_eq(_a.stats()["throttled"], 1)
	_a.advance(0.1)
	_a.advance(0.05)
	_a.apply_events(AudioTestRows.rows([AudioTestRows.hit(3, 1, 2)]))
	assert_eq(_a.stats()["played"], 2)


func test_ui_kinds_and_unknown() -> void:
	for kind: StringName in [&"click", &"focus", &"confirm"]:
		assert_true(_a.play_ui(kind))
	assert_false(_a.play_ui(&"explode"))
	assert_eq(_cues(), [&"ui_click", &"ui_focus", &"ui_confirm"] as Array[StringName])


func test_determinism_same_input_same_requests_and_replay_after_clear() -> void:
	var items: Array = [AudioTestRows.hit(1, 1, 2), AudioTestRows.death(2, 2), AudioTestRows.hit(3, 2, 1)]
	_a.apply_events(AudioTestRows.rows(items))
	var first: Array[Dictionary] = _a.recent_requests()
	var other := AudioDirector.new()
	other.bind_player(1, &"warrior")
	other.apply_events(AudioTestRows.rows(items))
	assert_eq(other.recent_requests(), first)
	other.free()
	_a.clear()
	_a.bind_player(1, &"warrior")
	_a.apply_events(AudioTestRows.rows(items))
	assert_eq(_a.recent_requests(), first, "clear reseeds")


func test_buses_volume_and_mute_act_on_real_audioserver_buses() -> void:
	for bus: StringName in [&"Master", &"Sfx", &"Music"]:
		assert_gte(AudioServer.get_bus_index(bus), 0, String(bus))
	_a.set_master_volume(0.5)
	_a.set_sfx_volume(0.25)
	_a.set_music_volume(0.0)
	assert_almost_eq(_a.bus_volume_db(&"Master"), linear_to_db(0.5), 0.01)
	assert_almost_eq(_a.bus_volume_db(&"Sfx"), linear_to_db(0.25), 0.01)
	assert_lte(_a.bus_volume_db(&"Music"), -79.0)
	_a.set_muted(true)
	assert_true(_a.is_bus_muted(&"Master"))
	_a.set_muted(false)
	assert_false(_a.is_bus_muted(&"Master"))
	_a.set_master_volume(7.0)
	assert_eq(_a.master_volume(), 1.0, "clamped")
	_a.set_master_volume(1.0)
	_a.set_sfx_volume(1.0)
	_a.set_music_volume(1.0)
	assert_eq(AudioServer.get_bus_send(AudioServer.get_bus_index(&"Sfx")), &"Master")


func test_ambient_modes_crossfade_and_ignore_unknown_mode() -> void:
	_a.set_scene_mode(&"menu")
	for i: int in 12:
		_a.advance(0.1)
	assert_eq(_a.ambient_state()["menu"], 1.0)
	_a.set_scene_mode(&"nonsense")
	assert_eq(_a.scene_mode(), &"menu")
	_a.set_scene_mode(&"combat")
	for i: int in 12:
		_a.advance(0.1)
	assert_eq(_a.ambient_state()["menu"], 0.0)
	assert_eq(_a.ambient_state()["combat"], 1.0)


func test_missing_positions_do_not_suppress_cues() -> void:
	var row: Dictionary = AudioTestRows.hit(1, 1, 2)
	assert_false(row.has("target_position"))
	assert_eq(_a.apply_events(AudioTestRows.rows([row])), 1)
	assert_eq(_a.stats()["played"], 1)


func test_typed_player_hits_route_by_committed_origin_and_not_current_visual_class() -> void:
	_a.bind_player(1, &"base")
	var wand := AudioTestRows.hit(101, 1, 2)
	wand.merge({"typed": true, "origin_family_id": &"wand"}, true)
	var sword := AudioTestRows.hit(102, 1, 2)
	sword.merge({"typed": true, "origin_family_id": &"sword"}, true)
	var unknown := AudioTestRows.hit(103, 1, 2)
	unknown.merge({"typed": true, "origin_family_id": "unrecognized"}, true)
	var typed_enemy := AudioTestRows.hit(104, 2, 1)
	typed_enemy.merge({"typed": true, "origin_family_id": &"wand"}, true)
	assert_eq(_a.apply_events(AudioTestRows.rows([wand, sword, unknown, typed_enemy])), 4)
	assert_eq(_cues(), [&"mage_bolt", &"sword_slash", &"hit_soft", &"claw", &"player_hurt"] as Array[StringName])
	assert_eq(_a.apply_events(AudioTestRows.rows([wand])), 0, "Existing cue de-duplication still applies.")


func test_frontier_warning_is_scoped_and_silent_on_duplicate_or_player() -> void:
	var row := {"type": SimEvent.ACTION_STARTED, "actor_id": 4, "action_def_id": FrontierCombatContent.LAMENT,
		"generation": 1, "character_id": "char_1", "attempt_id": 1, "event_id": 9}
	assert_true(_a.apply_action(row))
	assert_false(_a.apply_action(row))
	row["actor_id"] = 1
	row["event_id"] = 10
	assert_false(_a.apply_action(row))
	assert_eq(_cues(), [&"arcane_nova"])
