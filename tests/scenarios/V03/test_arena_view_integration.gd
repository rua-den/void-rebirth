extends GutTest
## V03/V01 scenario through the real ArenaView: snapshot-driven locomotion, resolved events,
## stale-event rejection, retry/generation boundaries and presentation-clock pause.

const Support = preload("res://tests/unit/V01/rig_support.gd")


func _snapshot(generation: int, tick: int, at: Vector2, class_id: StringName = &"warrior") -> SimulationSnapshot:
	var snapshot := SimulationSnapshot.new()
	snapshot.generation = generation
	snapshot.tick = tick
	snapshot.running = true
	var player := CombatantSnapshot.new()
	player.team = Combatant.Team.PLAYER
	player.actor = ActorSnapshot.create(ActorRef.create(generation, 1), class_id, &"player", at, 20, 20, 150.0)
	snapshot.actors.append(player)
	return snapshot


func _rig(view: ArenaView) -> StickmanRig:
	return view.get_node("PlayerStickmanRig") as StickmanRig


func test_snapshots_drive_distance_based_running_and_events_drive_actions() -> void:
	var view: ArenaView = add_child_autofree(ArenaView.new())
	var at: Vector2 = Vector2(-200, 40)
	view.render(_snapshot(1, 1, at))
	var rig: StickmanRig = _rig(view)
	assert_almost_eq(rig.display_scale, 2.0, 0.0001, "ArenaView keeps the documented rig scale")
	for tick: int in range(2, 62):
		at.x += 2.5
		view.render(_snapshot(1, tick, at))
		rig._process(Support.DT)
	assert_eq(rig.current_pose, PlayerRig.Pose.RUN)
	assert_almost_eq(rig.stride_phase(), fposmod(150.0 / (2.0 * RigSpec.CYCLE_LENGTH), 1.0), 0.001, "60 ticks of travel = distance / stride length")
	assert_eq(rig.position, at)

	assert_true(view.play_combat_action(ActorRef.create(1, 1)), "the resolved event of the live player animates the rig")
	assert_eq(rig.current_pose, PlayerRig.Pose.ATTACK)
	assert_false(view.play_combat_action(ActorRef.create(2, 1)), "an event of a previous generation is rejected")
	assert_false(view.play_combat_action(ActorRef.create(1, 99)), "an event of another actor is rejected")
	Support.frames(rig, RigPoseSolver.ATTACK_DURATION + 0.1)
	assert_ne(rig.current_pose, PlayerRig.Pose.ATTACK)

	assert_true(rig.play_hurt(ActorRef.create(1, 1)))
	assert_eq(rig.current_pose, PlayerRig.Pose.HURT)
	assert_true(rig.play_death(ActorRef.create(1, 1)))
	Support.frames(rig, 1.5)
	assert_eq(rig.current_pose, PlayerRig.Pose.DEATH)
	assert_eq(rig.position, at, "death never moves the actor")


func test_retry_generation_boundary_replaces_the_dead_rig_with_a_fresh_one() -> void:
	var view: ArenaView = add_child_autofree(ArenaView.new())
	view.render(_snapshot(1, 5, Vector2(30, 30)))
	var first: StickmanRig = _rig(view)
	first.play_death(ActorRef.create(1, 1))
	Support.frames(first, 1.5)
	assert_true(first.is_dead())
	view.render(_snapshot(2, 1, Vector2(0, 0)))
	var fresh: StickmanRig = _rig(view)
	assert_false(fresh.is_dead(), "retry starts alive: no old pose or effect survives the boundary")
	assert_eq(fresh.actor_ref.generation, 2)
	assert_eq(fresh.current_pose, PlayerRig.Pose.IDLE)
	assert_false(fresh.play_death(ActorRef.create(1, 1)), "the previous run's death event is stale now")
	assert_false(fresh.is_dead())


func test_class_switch_rebuilds_with_the_same_rig_script() -> void:
	var view: ArenaView = add_child_autofree(ArenaView.new())
	view.render(_snapshot(1, 1, Vector2.ZERO, &"warrior"))
	var script: Script = _rig(view).get_script()
	assert_eq(_rig(view).class_id, &"warrior")
	view.render(_snapshot(2, 1, Vector2.ZERO, &"mage"))
	assert_eq(_rig(view).class_id, &"mage")
	assert_eq(_rig(view).get_script(), script, "Warrior and Mage share the same rig script")
	assert_true(view.play_combat_action(ActorRef.create(2, 1)))
	assert_eq(_rig(view).current_pose, PlayerRig.Pose.CAST, "the mage casts instead of swinging")


func test_pause_through_the_view_freezes_motion_and_resume_continues() -> void:
	var view: ArenaView = add_child_autofree(ArenaView.new())
	view.render(_snapshot(1, 1, Vector2(0, 0)))
	var rig: StickmanRig = _rig(view)
	view.play_combat_action(ActorRef.create(1, 1))
	Support.frames(rig, 0.1)
	var elapsed: float = rig.action_elapsed()
	view.set_presentation_clock(true, 2)
	Support.frames(rig, 1.0)
	assert_eq(rig.action_elapsed(), elapsed, "manual or minimize pause freezes combat motion")
	view.set_presentation_clock(false, 2)
	rig._process(0.05)
	assert_almost_eq(rig.action_elapsed(), elapsed + 0.1, 0.0001, "2x scales the presentation clock only")


func test_normal_entry_projects_committed_gear_and_holds_terminal_death_until_boundary() -> void:
	var view: ArenaView = add_child_autofree(ArenaView.new())
	view.set_player_equipment({"weapon": {"template_id": "warden_edge"}})
	view.render(_snapshot(7, 4, Vector2(12, 18)))
	var rig: StickmanRig = _rig(view)
	assert_eq(rig.gear_entry(&"weapon").template_id, &"warden_edge")
	view.retain_terminal_presentation()
	var terminal := _snapshot(7, 5, Vector2(12, 18))
	terminal.running = false
	terminal.actors.clear()
	view.render(terminal)

	var death: Dictionary = {
		"type": SimEvent.ACTOR_DIED, "generation": 7, "attempt_id": 3,
		"character_id": "player_warrior", "event_id": 9, "tick": 5,
		"actor_id": 1, "actor_position": Vector2(120, 180),
	}
	view.apply_combat_events([death])
	assert_true(rig.is_dead(), "resolved player death reaches the live arena rig")
	assert_eq(rig.position, Vector2(120, 180), "terminal death uses resolved anchor rather than stale interpolated position")
	assert_true(is_instance_valid(_rig(view)), "terminal empty snapshot does not erase the death presentation")
	assert_true(_rig(view).is_dead())
	view.clear_presentation()
	assert_eq(view.get_node_or_null("PlayerStickmanRig"), null, "retry/leave boundary clears terminal rig")


## V0.9 regression: a newly observed actor must exist before the resolved
## event delivered immediately after render(snapshot, true), not next frame.
func test_interpolated_snapshot_binds_player_before_event() -> void:
	var view: ArenaView = add_child_autofree(ArenaView.new())
	var ref := ActorRef.create(7, 1)
	view.render(_snapshot(7, 1, Vector2(25, 30), &"mage"), true)
	assert_true(view.play_combat_action(ref), "same-tick resolved cast reaches the freshly bound player")
	view.present_frame(0.5)
	var rig: StickmanRig = _rig(view)
	assert_eq(rig.actor_ref.generation, 7)
	assert_eq(rig.current_pose, PlayerRig.Pose.CAST)
	# The next generation must receive its own action immediately, too.
	view.render(_snapshot(8, 1, Vector2(5, 10)), true)
	assert_false(view.play_combat_action(ref), "old generation cannot animate a replacement")
	assert_true(view.play_combat_action(ActorRef.create(8, 1)))
	view.present_frame(0.5)
	assert_eq(_rig(view).actor_ref.generation, 8)
	assert_eq(_rig(view).current_pose, PlayerRig.Pose.ATTACK)


## Equal start/end positions do not mean zero path length. At 2x/4x the
## clock can emit several completed snapshots before one frame interpolation.
func test_batched_snapshots_preserve_gait_distance_across_reversal() -> void:
	var view: ArenaView = add_child_autofree(ArenaView.new())
	view.render(_snapshot(1, 1, Vector2.ZERO))
	var rig: StickmanRig = _rig(view)
	var initial_phase: float = rig.stride_phase()
	view.render(_snapshot(1, 2, Vector2(2.5, 0)), true)
	view.render(_snapshot(1, 3, Vector2.ZERO), true)
	view.present_frame(0.5)
	var expected := fposmod(initial_phase + 5.0 / (rig.display_scale * RigSpec.CYCLE_LENGTH), 1.0)
	assert_almost_eq(rig.stride_phase(), expected, 0.001, "both simulation segments contribute, not just net displacement")
	assert_almost_eq(rig.position.x, 1.25, 0.001, "display still blends the last two completed positions")
	var phase_after := rig.stride_phase()
	view.present_frame(0.75)
	assert_almost_eq(rig.stride_phase(), phase_after, 0.000001, "display-only interpolation does not advance gait a second time")


func test_stale_death_row_cannot_move_replacement_player() -> void:
	var view: ArenaView = add_child_autofree(ArenaView.new())
	var at := Vector2(12, 18)
	view.render(_snapshot(8, 1, at))
	var rig: StickmanRig = _rig(view)
	var stale: Dictionary = {
		"type": SimEvent.ACTOR_DIED, "generation": 7, "attempt_id": 3,
		"character_id": "player_warrior", "event_id": 9, "tick": 5,
		"actor_id": 1, "actor_position": Vector2(120, 180),
	}
	view.apply_combat_events([stale])
	assert_false(rig.is_dead(), "stale event cannot kill a new generation")
	assert_eq(rig.position, at, "stale event must not move its visual anchor either")
