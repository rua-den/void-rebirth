extends GutTest
## V03 locomotion: distance-driven phase, no stance-foot slide, lean, bob, knee lift, controlled
## weapon, trailing cape, no idle/run flicker, living idle.

const Support = preload("res://tests/unit/V01/rig_support.gd")
const Ch = RigPose.Ch
const SPEED_STEP: float = 2.5  ## 150 units/s at 60 Hz


func _run_east(rig: PlayerRig, ticks: int, start: Vector2 = Vector2(100, 50), step: float = SPEED_STEP) -> Vector2:
	var at: Vector2 = start
	for i: int in ticks:
		at.x += step
		Support.tick(rig, at)
	return at


func test_phase_advances_with_distance_not_with_time() -> void:
	var rig: PlayerRig = autofree(Support.make(&"warrior"))
	Support.frames(rig, 5.0)
	assert_eq(rig.stride_phase(), 0.0, "wall-clock time alone never advances the stride")
	Support.tick(rig, Vector2(0, 0))
	var before: float = rig.stride_phase()
	Support.tick(rig, Vector2(10.0, 0))
	var one: float = rig.stride_phase() - before
	assert_almost_eq(one, 10.0 / (2.0 * RigSpec.CYCLE_LENGTH), 0.0001, "phase = distance / (display scale * cycle length)")
	Support.tick(rig, Vector2(30.0, 0))
	var two: float = fposmod(rig.stride_phase() - before - one, 1.0)
	assert_almost_eq(two, 2.0 * one, 0.0001, "twice the distance in one snapshot is twice the phase")


func test_same_distance_gives_same_phase_regardless_of_snapshot_rate() -> void:
	var slow: PlayerRig = autofree(Support.make(&"warrior"))
	var fast: PlayerRig = autofree(Support.make(&"warrior"))
	Support.tick(slow, Vector2.ZERO)
	Support.tick(fast, Vector2.ZERO)
	for i: int in 20:
		Support.tick(slow, Vector2(float(i + 1) * 2.5, 0))
	for i: int in 10:
		Support.tick(fast, Vector2(float(i + 1) * 5.0, 0))
	assert_almost_eq(slow.stride_phase(), fast.stride_phase(), 0.0001)
	assert_gt(slow.stride_phase(), 0.1)


func test_stance_foot_does_not_slide_on_the_ground() -> void:
	for class_id: StringName in [&"warrior", &"mage"]:
		var rig: PlayerRig = autofree(Support.make(class_id, 2.0))
		var step: float = 2.5 if class_id == &"warrior" else 2.0
		var at: Vector2 = Vector2(100, 50)
		var runs: Array[Dictionary] = []
		var open: Dictionary = {&"Back": null, &"Front": null}
		for i: int in 260:
			at.x += step
			Support.tick(rig, at)
			if i < 30:
				continue
			for side: StringName in [&"Back", &"Front"]:
				var local: Vector2 = Support.ankle_local(rig, String(side))
				var world_x: float = rig.position.x + rig.scale.x * local.x
				var grounded: bool = local.y > -RigSpec.ANKLE_H - 0.02
				if grounded:
					if open[side] == null:
						open[side] = {"min": world_x, "max": world_x, "lmin": local.x, "lmax": local.x, "n": 0}
					var run: Dictionary = open[side]
					run.min = minf(run.min, world_x)
					run.max = maxf(run.max, world_x)
					run.lmin = minf(run.lmin, local.x)
					run.lmax = maxf(run.lmax, local.x)
					run.n += 1
				elif open[side] != null:
					runs.append(open[side])
					open[side] = null
		var complete: int = 0
		for run: Dictionary in runs:
			if run.n < 8:
				continue
			complete += 1
			assert_lt(run.max - run.min, 0.3, "%s stance foot drift %.3f world px over %d frames" % [class_id, run.max - run.min, run.n])
			assert_gt(run.lmax - run.lmin, RigSpec.STRIDE_STANCE * 0.6, "control: relative to the body the planted foot really travels (%.1f)" % (run.lmax - run.lmin))
		assert_gt(complete, 6, "%s planted both feet repeatedly during the run" % class_id)


func test_run_legs_are_extended_with_a_real_stride_and_knee_lift() -> void:
	var min_x: float = INF
	var max_x: float = -INF
	var max_lift: float = 0.0
	var min_hip: float = INF
	var max_hip: float = -INF
	for i: int in 64:
		var pose: RigPose = RigPoseSolver.run(&"warrior", float(i) / 64.0)
		for foot_x: float in [pose.v[Ch.F_FOOT_X], pose.v[Ch.B_FOOT_X]]:
			min_x = minf(min_x, foot_x)
			max_x = maxf(max_x, foot_x)
		max_lift = maxf(max_lift, maxf(pose.v[Ch.F_FOOT_LIFT], pose.v[Ch.B_FOOT_LIFT]))
		min_hip = minf(min_hip, pose.v[Ch.HIP_H])
		max_hip = maxf(max_hip, pose.v[Ch.HIP_H])
	assert_gte(max_x - min_x, RigSpec.STRIDE_STANCE - 0.01, "foot reach spans the full stride")
	assert_gte(max_lift, 9.0, "the swing leg lifts the foot clear of the ground (knee lift)")
	assert_gte(min_hip, 30.0, "no knee-bent squat: the pelvis stays high")
	assert_gte(max_hip - min_hip, 1.0, "the pelvis visibly bobs")
	var rig: PlayerRig = autofree(Support.make(&"warrior", 2.0))
	_run_east(rig, 90)
	var leg_reach: float = RigSpec.THIGH + RigSpec.SHIN
	var shortest: float = INF
	for i: int in 60:
		_run_east(rig, 1, Vector2(100 + 2.5 * 90 + float(i) * 2.5, 50))
		var stance: Vector2 = Support.ankle_local(rig, "Front") if Support.ankle_local(rig, "Front").y > -3.02 else Support.ankle_local(rig, "Back")
		shortest = minf(shortest, (stance - rig._pelvis.position).length())
	assert_gt(shortest, leg_reach * 0.86, "stance leg stays extended (%.1f of %.1f)" % [shortest, leg_reach])


func test_pelvis_bobs_twice_per_stride() -> void:
	var values: Array[float] = []
	for i: int in 96:
		values.append(RigPoseSolver.run(&"warrior", float(i) / 96.0).v[Ch.HIP_H])
	var minima: int = 0
	for i: int in values.size():
		var prev: float = values[(i + values.size() - 1) % values.size()]
		var next: float = values[(i + 1) % values.size()]
		if values[i] < prev and values[i] <= next:
			minima += 1
	assert_eq(minima, 2, "one bob per step, two per full stride")


func test_torso_leans_forward_into_travel_and_returns_upright_at_rest() -> void:
	var rig: PlayerRig = autofree(Support.make(&"warrior"))
	var idle_lean: float = rig._torso.rotation
	assert_lt(absf(idle_lean), deg_to_rad(6.0))
	var at: Vector2 = _run_east(rig, 60)
	var lean: float = rig._torso.rotation
	assert_between(rad_to_deg(lean), 8.0, 12.5, "torso leans ~8-12 degrees (%.1f)" % rad_to_deg(lean))
	for i: int in 60:
		Support.tick(rig, at)
	assert_lt(absf(rig._torso.rotation), deg_to_rad(7.0), "upright again after stopping")


func test_arms_counter_swing_modestly_and_the_weapon_never_windmills() -> void:
	for class_id: StringName in [&"warrior", &"mage"]:
		var weapon_min: float = INF
		var weapon_max: float = -INF
		var front_min: float = INF
		var front_max: float = -INF
		var back_min: float = INF
		var back_max: float = -INF
		for i: int in 64:
			var pose: RigPose = RigPoseSolver.run(class_id, float(i) / 64.0)
			weapon_min = minf(weapon_min, pose.v[Ch.WEAPON])
			weapon_max = maxf(weapon_max, pose.v[Ch.WEAPON])
			front_min = minf(front_min, pose.v[Ch.F_ARM])
			front_max = maxf(front_max, pose.v[Ch.F_ARM])
			back_min = minf(back_min, pose.v[Ch.B_ARM])
			back_max = maxf(back_max, pose.v[Ch.B_ARM])
			if i == 0:
				var opposite: RigPose = RigPoseSolver.run(class_id, 0.0)
				assert_lt(opposite.v[Ch.F_ARM], opposite.v[Ch.B_ARM], "arms counter-swing: front arm back while the back arm is forward")
		assert_lt(weapon_max - weapon_min, 0.25, "%s weapon axis stays controlled (%.2f rad)" % [class_id, weapon_max - weapon_min])
		assert_lt(front_max - front_min, 0.7, "%s weapon arm swings only a little" % class_id)
		assert_gt(back_max - back_min, 1.0, "%s free arm pumps" % class_id)
	var rig: PlayerRig = autofree(Support.make(&"warrior", 2.0))
	var tip_min: float = INF
	var tip_max: float = -INF
	var at: Vector2 = _run_east(rig, 40)
	for i: int in 50:
		at = _run_east(rig, 1, at)
		var tip: Vector2 = rig.rig_local(rig.anchor(&"WeaponAnchor"), Vector2(26, 0))
		tip_min = minf(tip_min, tip.y)
		tip_max = maxf(tip_max, tip.y)
	assert_lt(tip_max - tip_min, 18.0, "blade tip height varies only with the run bob (%.1f)" % (tip_max - tip_min))


func test_cape_trails_opposite_to_motion_in_both_directions() -> void:
	for direction: float in [1.0, -1.0]:
		var rig: PlayerRig = autofree(Support.make(&"warrior"))
		var at: Vector2 = Vector2(500, 0)
		for i: int in 40:
			at.x += direction * SPEED_STEP
			Support.tick(rig, at)
		assert_gt(rig._mantle.swing, 0.35, "cape streams behind while running (direction %s)" % direction)
		assert_eq(signf(rig.scale.x), direction, "mirrored by the rig scale, so 'behind' stays local -X")
		for i: int in 90:
			Support.tick(rig, at)
		assert_lt(rig._mantle.swing, 0.2, "cape settles after stopping")


func test_no_idle_run_flicker_for_tiny_displacement_or_stop_and_go() -> void:
	var rig: PlayerRig = autofree(Support.make(&"warrior"))
	var at: Vector2 = Vector2(10, 10)
	for i: int in 60:
		at.x += 0.01
		Support.tick(rig, at)
	assert_eq(rig.current_pose, PlayerRig.Pose.IDLE, "sub-epsilon drift never starts the run pose")
	assert_eq(rig.stride_phase(), 0.0)
	var changes: int = 0
	var last: int = rig.current_pose
	for i: int in 180:
		if (i / 3) % 2 == 0:
			at.x += SPEED_STEP
		Support.tick(rig, at)
		if rig.current_pose != last:
			changes += 1
			last = rig.current_pose
	assert_lte(changes, 2, "stop-and-go ticks every 3 frames hold the run pose instead of flickering (%d changes)" % changes)
	assert_eq(rig.current_pose, PlayerRig.Pose.RUN)
	for i: int in 40:
		Support.tick(rig, at)
	assert_eq(rig.current_pose, PlayerRig.Pose.IDLE, "a real stop returns to idle")


func test_actor_stopping_to_attack_does_not_flicker() -> void:
	var rig: PlayerRig = autofree(Support.make(&"warrior"))
	var at: Vector2 = _run_east(rig, 40)
	assert_eq(rig.current_pose, PlayerRig.Pose.RUN)
	assert_true(rig.play_combat_action(rig.actor_ref))
	assert_eq(rig.current_pose, PlayerRig.Pose.ATTACK)
	var seen: Dictionary = {}
	for i: int in 20:
		Support.tick(rig, at)
		seen[rig.current_pose] = true
	assert_false(seen.has(PlayerRig.Pose.RUN), "no run pose is shown while the attack plays at a standstill")
	assert_false(seen.has(PlayerRig.Pose.IDLE))


func test_idle_is_alive_not_a_frozen_mannequin() -> void:
	for class_id: StringName in [&"warrior", &"mage"]:
		var rig: PlayerRig = autofree(Support.make(class_id))
		var first: PackedFloat64Array = Support.fingerprint(rig)
		Support.frames(rig, 1.1)
		var second: PackedFloat64Array = Support.fingerprint(rig)
		var largest: float = 0.0
		for i: int in first.size():
			largest = maxf(largest, absf(first[i] - second[i]))
		assert_gt(largest, 0.01, "%s breathes and shifts weight while idle" % class_id)
		assert_eq(rig.current_pose, PlayerRig.Pose.IDLE)
		assert_true(RigPoseSolver.idle(class_id, 3.7).is_finite_pose())
