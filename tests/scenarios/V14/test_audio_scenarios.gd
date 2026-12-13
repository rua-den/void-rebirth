extends GutTest
## V14 scenario: a long 4x add-wave with retry, driven only through the public API.

func test_four_x_add_wave_stays_bounded_and_retry_is_silent() -> void:
	var a := AudioDirector.new()
	a.bind_player(1, &"mage")
	a.bind_boss(99)
	a.set_presentation_clock(false, 4)
	var peak_live: int = 0
	var event_id: int = 0
	for tick: int in 200:
		var items: Array = []
		for k: int in 6:
			event_id += 1
			items.append(AudioTestRows.hit(event_id, 1 if k % 2 == 0 else 2 + k, 2 + k))
		if tick % 7 == 0:
			event_id += 1
			items.append(AudioTestRows.death(event_id, 20 + tick))
		a.apply_events(AudioTestRows.rows(items))
		a.apply_reward(AudioTestRows.reward("s%d" % tick, 3, "admitted"))
		a.advance(0.05)
		peak_live = maxi(peak_live, a.live_voices())
	assert_lte(peak_live, 6, "4x voice cap")
	assert_gt(a.stats()["played"], 0)
	assert_lt(a.stats()["played"], event_id + 200, "audio is thinned relative to events")
	a.apply_events(AudioTestRows.rows([AudioTestRows.hit(1, 1, 2, 2)]))
	assert_eq(a.live_voices(), 1, "retry attempt purged old voices")
	a.clear()
	assert_eq(a.live_voices(), 0)
	assert_eq(a.stats()["seen"], 0)
	a.free()


func test_director_inside_tree_plays_headless_without_crashing() -> void:
	var a := AudioDirector.new()
	add_child_autofree(a)
	a.bind_player(1, &"warrior")
	a.set_scene_mode(&"combat")
	a.apply_events(AudioTestRows.rows([AudioTestRows.hit(1, 1, 2), AudioTestRows.death(2, 2)]))
	a.play_ui(&"click")
	a.set_presentation_clock(true, 2)
	a.set_presentation_clock(false, 1)
	for i: int in 20:
		a.advance(0.1)
	assert_eq(a.live_voices(), 0)
	assert_eq(a.ambient_state()["combat"], 1.0)
