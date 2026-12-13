extends GutTest
## V03 attack, cast, hurt, death: resolved-event triggers, stale rejection, priority, coalescing,
## pause/scale behaviour, preview-only dash. Animation never feeds back into the simulation.

const Support = preload("res://tests/unit/V01/rig_support.gd")
const Ch = RigPose.Ch
const CLASSES: Array[StringName] = [&"warrior", &"mage"]


func _stale_refs(rig: PlayerRig) -> Array[ActorRef]:
	return [
		ActorRef.create(rig.actor_ref.generation + 1, rig.actor_ref.actor_id),
		ActorRef.create(rig.actor_ref.generation, rig.actor_ref.actor_id + 1),
		ActorRef.none(),
	]


func test_stale_refs_are_rejected_for_attack_hurt_and_death() -> void:
	for class_id: StringName in CLASSES:
		var rig: PlayerRig = autofree(Support.make(class_id, 2.0, 5, 9))
		for stale: ActorRef in _stale_refs(rig):
			assert_false(rig.play_combat_action(stale), "stale attack ref rejected")
			assert_false(rig.play_hurt(stale), "stale hurt ref rejected")
			assert_false(rig.play_death(stale), "stale death ref rejected")
		assert_eq(rig.current_pose, PlayerRig.Pose.IDLE, "a rejected event changes nothing")
		assert_false(rig.is_dead())
		assert_eq(rig.action_elapsed(), 0.0)
		assert_true(rig.play_combat_action(ActorRef.create(5, 9)), "the live reference is accepted")


func test_unconfigured_rig_rejects_every_event() -> void:
	var rig: PlayerRig = autofree(PlayerRig.new())
	assert_false(rig.play_combat_action(ActorRef.create(1, 1)))
	assert_false(rig.play_hurt(ActorRef.create(1, 1)))
	assert_false(rig.play_death(ActorRef.create(1, 1)))


func test_attack_and_cast_start_immediately_with_class_distinct_poses() -> void:
	var warrior: PlayerRig = autofree(Support.make(&"warrior"))
	var mage: PlayerRig = autofree(Support.make(&"mage"))
	assert_true(warrior.play_combat_action(warrior.actor_ref))
	assert_true(mage.play_combat_action(mage.actor_ref))
	assert_eq(warrior.current_pose, PlayerRig.Pose.ATTACK, "the pose changes in the same call as the event (never delayed)")
	assert_eq(mage.current_pose, PlayerRig.Pose.CAST)
	var apart: float = 0.0
	for t: float in [0.15, 0.24, 0.34, 0.5]:
		var a: RigPose = RigPoseSolver.action(&"warrior", t)
		var b: RigPose = RigPoseSolver.action(&"mage", t)
		for i: int in Ch.COUNT:
			apart += absf(a.v[i] - b.v[i])
	assert_gt(apart, 10.0, "melee strike and ranged cast have clearly different silhouettes")
	var strike: RigPose = RigPoseSolver.action(&"warrior", RigPoseSolver.action_impact_time(&"warrior"))
	var release: RigPose = RigPoseSolver.action(&"mage", RigPoseSolver.action_impact_time(&"mage"))
	assert_gt(strike.v[Ch.F_FOOT_X] - strike.v[Ch.B_FOOT_X], 22.0, "warrior lunges into the strike")
	assert_lt(release.v[Ch.F_FOOT_X] - release.v[Ch.B_FOOT_X], 22.0, "mage casts from a planted stance")


func test_action_has_anticipation_strike_follow_through_and_recovery() -> void:
	for class_id: StringName in CLASSES:
		var duration: float = RigPoseSolver.action_duration(class_id)
		var start: RigPose = RigPoseSolver.action(class_id, 0.0)
		var windup: RigPose = RigPoseSolver.action(class_id, RigPoseSolver.action_windup_time(class_id))
		var strike: RigPose = RigPoseSolver.action(class_id, RigPoseSolver.action_impact_time(class_id) + 0.04)
		var follow: RigPose = RigPoseSolver.action(class_id, duration * 0.72)
		var end: RigPose = RigPoseSolver.action(class_id, duration)
		assert_lt(windup.v[Ch.LEAN], start.v[Ch.LEAN] - 0.1, "%s leans back in anticipation" % class_id)
		assert_gt(strike.v[Ch.LEAN], start.v[Ch.LEAN] + 0.15, "%s drives forward at the strike" % class_id)
		assert_gt(windup.v[Ch.F_ARM], start.v[Ch.F_ARM] + 1.0, "%s raises the weapon arm for the windup" % class_id)
		assert_lt(strike.v[Ch.F_ARM], windup.v[Ch.F_ARM] - 0.4, "%s then brings it through" % class_id)
		assert_gt(follow.v[Ch.LEAN], start.v[Ch.LEAN], "%s follows through" % class_id)
		for i: int in Ch.COUNT:
			assert_almost_eq(end.v[i], start.v[i], 0.0001, "%s recovers to the neutral stance (channel %d)" % [class_id, i])
		assert_true(strike.is_finite_pose())


func test_action_duration_is_fixed_and_independent_of_anything_but_the_clock() -> void:
	for class_id: StringName in CLASSES:
		var rig: PlayerRig = autofree(Support.make(class_id))
		var before: Vector2 = rig.position
		assert_true(rig.play_combat_action(rig.actor_ref))
		var elapsed: float = 0.0
		while rig.current_pose in [PlayerRig.Pose.ATTACK, PlayerRig.Pose.CAST] and elapsed < 3.0:
			rig._process(Support.DT)
			elapsed += Support.DT
		assert_almost_eq(elapsed, RigPoseSolver.action_duration(class_id), 0.03, "%s action lasts exactly its authored duration" % class_id)
		assert_eq(rig.position, before, "the action never moves the actor (no root motion)")
		assert_eq(rig.current_pose, PlayerRig.Pose.IDLE)


func test_hurt_flinches_with_knock_back_lean_and_is_brief() -> void:
	for class_id: StringName in CLASSES:
		var rig: PlayerRig = autofree(Support.make(class_id))
		assert_true(rig.play_hurt(rig.actor_ref))
		assert_eq(rig.current_pose, PlayerRig.Pose.HURT)
		Support.frames(rig, 0.07)
		assert_lt(rig._torso.rotation, -0.25, "%s leans back from the blow" % class_id)
		assert_lt(rig._pelvis.position.x, -2.0, "%s is knocked back" % class_id)
		var elapsed: float = 0.07
		while rig.current_pose == PlayerRig.Pose.HURT and elapsed < 2.0:
			rig._process(Support.DT)
			elapsed += Support.DT
		assert_lt(elapsed, 0.45, "the flinch is brief")
		assert_eq(rig.current_pose, PlayerRig.Pose.IDLE)


func test_death_collapses_holds_and_is_noninteractive() -> void:
	for class_id: StringName in CLASSES:
		var rig: PlayerRig = autofree(Support.make(class_id))
		var standing: float = rig.body_height()
		assert_true(rig.play_death(rig.actor_ref))
		assert_eq(rig.current_pose, PlayerRig.Pose.DEATH)
		Support.frames(rig, 1.3)
		assert_lt(rig._pelvis.position.y, 0.0)
		assert_gt(rig._pelvis.position.y, -9.0, "%s hip is on the ground" % class_id)
		assert_lt(rig._torso.rotation, -1.3, "%s lies on its back" % class_id)
		var held: PackedFloat64Array = Support.fingerprint(rig)
		Support.frames(rig, 6.0)
		var later: PackedFloat64Array = Support.fingerprint(rig)
		for i: int in held.size():
			assert_almost_eq(later[i], held[i], 0.05, "the collapsed pose is held, not looped")
		assert_lt(rig.body_height(), standing * 0.5)
		assert_false(rig.play_combat_action(rig.actor_ref), "a dead rig takes no further events")
		assert_false(rig.play_hurt(rig.actor_ref))
		assert_eq(rig.current_pose, PlayerRig.Pose.DEATH)
		var at: Vector2 = Vector2(50, 50)
		for i: int in 30:
			at.x += 2.5
			Support.tick(rig, at)
		assert_eq(rig.current_pose, PlayerRig.Pose.DEATH, "movement snapshots never revive the corpse")
		assert_eq(rig.stride_phase(), 0.0)


func test_death_is_cleared_by_reconfigure_for_retry() -> void:
	var rig: PlayerRig = autofree(Support.make(&"warrior"))
	rig.play_death(rig.actor_ref)
	Support.frames(rig, 1.5)
	assert_true(rig.is_dead())
	var old_ref: ActorRef = rig.actor_ref
	rig.configure(ActorRef.create(old_ref.generation + 1, old_ref.actor_id), &"warrior")
	assert_false(rig.is_dead())
	assert_false(rig.play_hurt(old_ref), "the previous run's reference stays stale")
	assert_true(rig.play_hurt(rig.actor_ref))
	var reference: PlayerRig = autofree(Support.make(&"warrior"))
	assert_almost_eq(rig.body_height(), reference.body_height(), 6.0, "standing again")


func test_priority_death_over_hurt_over_action_over_locomotion_over_idle() -> void:
	var rig: PlayerRig = autofree(Support.make(&"warrior"))
	var at: Vector2 = Vector2(0, 0)
	for i: int in 30:
		at.x += 2.5
		Support.tick(rig, at)
	assert_eq(rig.current_pose, PlayerRig.Pose.RUN, "locomotion beats idle")
	rig.play_combat_action(rig.actor_ref)
	assert_eq(rig.current_pose, PlayerRig.Pose.ATTACK, "attack beats locomotion")
	Support.tick(rig, at)
	rig.play_hurt(rig.actor_ref)
	assert_eq(rig.current_pose, PlayerRig.Pose.HURT, "hurt beats attack and cancels it")
	assert_eq(rig.action_elapsed(), 0.0)
	rig.play_combat_action(rig.actor_ref)
	assert_eq(rig.current_pose, PlayerRig.Pose.HURT, "an attack during a flinch does not override it")
	assert_true(rig.has_pending_action(), "it is kept as one bounded pending action")
	Support.frames(rig, RigPoseSolver.HURT_DURATION + 0.02)
	assert_eq(rig.current_pose, PlayerRig.Pose.ATTACK, "the pending attack plays right after the flinch")
	assert_false(rig.has_pending_action())
	rig.play_hurt(rig.actor_ref)
	rig.play_death(rig.actor_ref)
	assert_eq(rig.current_pose, PlayerRig.Pose.DEATH, "death beats everything")
	rig.play_hurt(rig.actor_ref)
	assert_eq(rig.current_pose, PlayerRig.Pose.DEATH)


func test_pending_action_expires_instead_of_replaying_late() -> void:
	var rig: PlayerRig = autofree(Support.make(&"warrior"))
	rig.play_hurt(rig.actor_ref)
	rig.play_combat_action(rig.actor_ref)
	assert_true(rig.has_pending_action())
	rig._pending_age = PlayerRig.PENDING_TTL + 0.1
	Support.frames(rig, 0.05)
	assert_false(rig.has_pending_action(), "stale cosmetic backlog is dropped")
	Support.frames(rig, RigPoseSolver.HURT_DURATION)
	assert_eq(rig.current_pose, PlayerRig.Pose.IDLE, "the dropped action never plays")


func test_backlog_is_bounded_when_events_burst_at_4x() -> void:
	for class_id: StringName in CLASSES:
		var rig: PlayerRig = autofree(Support.make(class_id))
		rig.set_presentation_clock(false, 4)
		var starts: int = 0
		var last_elapsed: float = 0.0
		for i: int in 120:
			rig.play_combat_action(rig.actor_ref)
			rig.play_combat_action(rig.actor_ref)
			rig._process(Support.DT)
			if rig.action_elapsed() < last_elapsed:
				starts += 1
			last_elapsed = rig.action_elapsed()
		var presentation_seconds: float = 120.0 * Support.DT * 4.0
		var ceiling: int = ceili(presentation_seconds / (RigPoseSolver.action_duration(class_id) * 0.55)) + 1
		assert_lt(starts, 240, "%s: 240 events do not become 240 animations" % class_id)
		assert_lte(starts, ceiling, "%s: plays are bounded by presentation time, not by event count (%d <= %d)" % [class_id, starts, ceiling])
		rig.set_presentation_clock(false, 1)
		var guard: int = 0
		while rig.current_pose != PlayerRig.Pose.IDLE and guard < 400:
			rig._process(Support.DT)
			guard += 1
		assert_eq(rig.current_pose, PlayerRig.Pose.IDLE, "%s: no stuck pose after the burst" % class_id)
		assert_false(rig.has_pending_action())


func test_pause_freezes_the_pose_and_speed_scales_the_presentation_clock() -> void:
	var rig: PlayerRig = autofree(Support.make(&"warrior"))
	rig.play_combat_action(rig.actor_ref)
	Support.frames(rig, 0.1)
	var elapsed: float = rig.action_elapsed()
	var clock: float = rig._clock
	var frozen: PackedFloat64Array = Support.fingerprint(rig)
	rig.set_presentation_clock(true, 4)
	for i: int in 30:
		rig._process(0.1)
	assert_eq(rig.action_elapsed(), elapsed, "paused: the action does not advance")
	assert_eq(rig._clock, clock)
	assert_eq(Support.fingerprint(rig), frozen, "paused: no joint moves")
	assert_eq(rig.current_pose, PlayerRig.Pose.ATTACK, "pause keeps the pose, it does not cancel it")
	for speed: int in [1, 2, 4]:
		rig.set_presentation_clock(false, speed)
		var before: float = rig.action_elapsed()
		rig._process(0.03)
		assert_almost_eq(rig.action_elapsed() - before, 0.03 * speed, 0.0001, "%dx scales the action clock" % speed)
	rig.set_presentation_clock(false, 1)
	rig._process(0.05)
	assert_gt(rig.action_elapsed(), elapsed, "resume continues from where it paused")


func test_paused_rig_ignores_distance_for_the_clock_but_still_mirrors_snapshots() -> void:
	var rig: PlayerRig = autofree(Support.make(&"warrior"))
	rig.set_presentation_clock(true, 1)
	var at: Vector2 = Vector2.ZERO
	for i: int in 20:
		at.x += 2.5
		Support.tick(rig, at)
	assert_eq(rig.position, at, "position still follows the snapshot while paused")
	assert_eq(rig.run_weight(), 0.0, "locomotion blend is frozen while paused")
	assert_eq(rig._clock, 0.0)


func test_dash_is_preview_only_and_cannot_be_started_by_events() -> void:
	var rig: PlayerRig = autofree(Support.make(&"warrior"))
	var at: Vector2 = Vector2(12, 34)
	rig.position = at
	assert_true(rig.preview_pose(&"dash"))
	assert_eq(rig.current_pose, PlayerRig.Pose.DASH)
	Support.frames(rig, 0.5)
	assert_eq(rig.position, at, "a dash preview never moves the actor")
	assert_true(rig.play_combat_action(rig.actor_ref))
	assert_eq(rig.current_pose, PlayerRig.Pose.ATTACK, "a live event replaces the preview")
	Support.frames(rig, RigPoseSolver.ATTACK_DURATION + 0.1)
	assert_eq(rig.current_pose, PlayerRig.Pose.IDLE, "and the preview does not come back")


func test_preview_poses_loop_without_getting_stuck() -> void:
	for pose_name: StringName in [&"run", &"attack", &"cast", &"hurt", &"death"]:
		var rig: PlayerRig = autofree(Support.make(&"mage" if pose_name == &"cast" else &"warrior"))
		assert_true(rig.preview_pose(pose_name))
		var seen: Dictionary = {}
		for i: int in 360:
			rig._process(Support.DT)
			seen[rig.current_pose] = true
			assert_true(rig._pelvis.position.is_finite())
		assert_true(seen.size() >= 1)
		if pose_name in [&"attack", &"cast", &"hurt"]:
			assert_true(seen.size() >= 2, "%s preview loops back through its pose" % pose_name)
