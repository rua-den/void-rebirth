class_name RigPoseSolver
extends RefCounted
## Pure pose authoring for the shared rig: idle, distance-driven run, attack, cast, hurt, death and
## the preview-only dash. No nodes, no clock access, no simulation data; every function maps
## (class, phase/time) to a RigPose so it can be unit tested and never alters combat timing.

const Ch = RigPose.Ch

const ATTACK_DURATION: float = 0.56
const CAST_DURATION: float = 0.78
const HURT_DURATION: float = 0.30
const DEATH_DURATION: float = 1.0
const DASH_DURATION: float = 0.4

const _RUN_HIP_HIGH: float = 34.5
const _RUN_HIP_LOW: float = 32.6
const _RUN_LEAN: float = 0.19
const _SWING_LIFT: float = 10.5

static var _tracks: Dictionary = {}


static func is_mage(class_id: StringName) -> bool:
	return class_id == &"mage"


static func idle(class_id: StringName, clock: float) -> RigPose:
	var breath: float = sin(clock * TAU / 2.6)
	var shift: float = sin(clock * TAU / 5.2)
	var pose := RigPose.new()
	pose.v[Ch.LEAN] = 0.06 + 0.014 * breath
	pose.v[Ch.HEAD_TILT] = -0.03 + 0.015 * sin(clock * TAU / 5.2)
	pose.v[Ch.PELVIS_X] = 1.4 * shift
	pose.v[Ch.HIP_H] = 33.9 + 0.35 * breath
	pose.v[Ch.SHOULDER_Y] = -0.55 * breath
	pose.v[Ch.B_FOOT_X] = -5.5
	pose.v[Ch.F_FOOT_X] = 6.5
	pose.v[Ch.B_ARM] = -0.18 + 0.05 * breath
	pose.v[Ch.B_FORE] = 0.85
	if is_mage(class_id):
		pose.v[Ch.F_ARM] = 0.30 + 0.03 * breath
		pose.v[Ch.F_FORE] = 1.35
		pose.v[Ch.WEAPON] = -1.50 + 0.025 * sin(clock * TAU / 2.6)
		pose.v[Ch.B_ARM] = 0.22 + 0.05 * breath
		pose.v[Ch.B_FORE] = 0.75
	else:
		pose.v[Ch.F_ARM] = 0.55 + 0.04 * sin(clock * TAU / 2.6 + 0.6)
		pose.v[Ch.F_FORE] = 1.55
		pose.v[Ch.WEAPON] = -1.0 + 0.03 * sin(clock * TAU / 2.6)
	return pose


## Stance foot offset (x), foot lift and pitch for one leg at `p` in [0,1) of the stride.
static func foot_cycle(p: float) -> Vector3:
	var s: float = RigSpec.STRIDE_STANCE
	var duty: float = RigSpec.STANCE_DUTY
	if p < duty:
		var u: float = p / duty
		return Vector3(s * 0.5 - s * u, 0.0, -0.3 + 0.85 * pow(u, 1.5))
	var w: float = (p - duty) / (1.0 - duty)
	var wp: float = pow(w, 1.5)
	var e: float = wp * wp * (3.0 - 2.0 * wp)
	var pitch: float
	if w < 0.3:
		pitch = lerpf(0.55, 1.0, w / 0.3)
	else:
		var k: float = (w - 0.3) / 0.7
		pitch = lerpf(1.0, -0.3, k * k * (3.0 - 2.0 * k))
	return Vector3(-s * 0.5 + s * e, _SWING_LIFT * sin(PI * pow(w, 0.6)), pitch)


static func run(class_id: StringName, phase: float) -> RigPose:
	var ph: float = fposmod(phase, 1.0)
	var front: Vector3 = foot_cycle(ph)
	var back: Vector3 = foot_cycle(fposmod(ph + 0.5, 1.0))
	var dip: float = 0.5 * (1.0 + cos(4.0 * PI * (ph - RigSpec.STANCE_DUTY * 0.5)))
	var c: float = cos(TAU * ph)
	var pose := RigPose.new()
	pose.v[Ch.LEAN] = _RUN_LEAN + 0.022 * (dip - 0.5)
	pose.v[Ch.HEAD_TILT] = -0.13
	pose.v[Ch.PELVIS_X] = 1.6
	pose.v[Ch.HIP_H] = lerpf(_RUN_HIP_HIGH, _RUN_HIP_LOW, dip)
	pose.v[Ch.SHOULDER_Y] = 0.5 * (dip - 0.5)
	pose.v[Ch.SHOULDER_X] = 0.8 * c
	pose.v[Ch.F_FOOT_X] = front.x
	pose.v[Ch.F_FOOT_LIFT] = front.y
	pose.v[Ch.F_FOOT_PITCH] = front.z
	pose.v[Ch.B_FOOT_X] = back.x
	pose.v[Ch.B_FOOT_LIFT] = back.y
	pose.v[Ch.B_FOOT_PITCH] = back.z
	pose.v[Ch.B_ARM] = 0.30 + 0.85 * c
	pose.v[Ch.B_FORE] = 1.5 + 0.3 * c
	if is_mage(class_id):
		pose.v[Ch.F_ARM] = 0.34 - 0.2 * c
		pose.v[Ch.F_FORE] = 1.5
		pose.v[Ch.WEAPON] = -1.38 + 0.05 * c
	else:
		pose.v[Ch.F_ARM] = 0.42 - 0.30 * c
		pose.v[Ch.F_FORE] = 1.7
		pose.v[Ch.WEAPON] = -1.05 + 0.08 * c
	return pose


static func dash(class_id: StringName) -> RigPose:
	var pose := idle(class_id, 0.0)
	return RigPose.derive(pose, {
		Ch.LEAN: 0.62, Ch.HEAD_TILT: -0.4, Ch.PELVIS_X: 3.0, Ch.HIP_H: 28.0,
		Ch.F_FOOT_X: 17.0, Ch.F_FOOT_LIFT: 3.0, Ch.F_FOOT_PITCH: -0.2,
		Ch.B_FOOT_X: -19.0, Ch.B_FOOT_LIFT: 9.0, Ch.B_FOOT_PITCH: 1.0,
		Ch.F_ARM: -0.7, Ch.F_FORE: 0.5, Ch.B_ARM: -1.0, Ch.B_FORE: 0.4,
		Ch.WEAPON: -0.25 if not is_mage(class_id) else -0.5,
	})


static func action_duration(class_id: StringName) -> float:
	return CAST_DURATION if is_mage(class_id) else ATTACK_DURATION


## Pose of the attack (Warrior) or cast (Mage) at `t` seconds after the resolved event.
static func action(class_id: StringName, t: float) -> RigPose:
	return RigKey.sample(_track(&"action", class_id), t)


static func hurt(class_id: StringName, t: float) -> RigPose:
	return RigKey.sample(_track(&"hurt", class_id), t)


static func death(class_id: StringName, t: float) -> RigPose:
	return RigKey.sample(_track(&"death", class_id), t)


## Blend weight of an overlay: ramps in over `fade_in`, out over `fade_out` before `duration`.
static func envelope(t: float, duration: float, fade_in: float, fade_out: float) -> float:
	var up: float = smoothstep(0.0, maxf(0.0001, fade_in), t)
	var down: float = 1.0 - smoothstep(duration - fade_out, duration, t)
	return clampf(up * down, 0.0, 1.0)


## Time inside the action at which the anticipation (windup) pose is reached.
static func action_windup_time(class_id: StringName) -> float:
	return 0.24 if is_mage(class_id) else 0.15


## Time (seconds) inside the action where the strike or release lands.
static func action_impact_time(class_id: StringName) -> float:
	return 0.30 if is_mage(class_id) else 0.24


static func _track(kind: StringName, class_id: StringName) -> Array[RigKey]:
	var id: StringName = StringName("%s/%s" % [kind, &"mage" if is_mage(class_id) else &"warrior"])
	if not _tracks.has(id):
		match kind:
			&"action":
				_tracks[id] = _cast_track(class_id) if is_mage(class_id) else _attack_track(class_id)
			&"hurt":
				_tracks[id] = _hurt_track(class_id)
			_:
				_tracks[id] = _death_track(class_id)
	return _tracks[id]


static func _attack_track(class_id: StringName) -> Array[RigKey]:
	var n: RigPose = idle(class_id, 0.0)
	var keys: Array[RigKey] = []
	keys.append(RigKey.at(0.0, n))
	keys.append(RigKey.at(0.15, RigPose.derive(n, {
		Ch.LEAN: -0.24, Ch.HEAD_TILT: -0.05, Ch.PELVIS_X: -2.5, Ch.HIP_H: 31.6, Ch.SHOULDER_X: -2.2,
		Ch.B_FOOT_X: -10.0, Ch.F_FOOT_X: 3.5,
		Ch.F_ARM: 3.05, Ch.F_FORE: 1.25, Ch.WEAPON: -2.35, Ch.B_ARM: 0.95, Ch.B_FORE: 0.55,
	}), RigKey.Ease.OUT))
	keys.append(RigKey.at(0.24, RigPose.derive(n, {
		Ch.LEAN: 0.46, Ch.HEAD_TILT: -0.2, Ch.PELVIS_X: 5.5, Ch.HIP_H: 28.9, Ch.SHOULDER_X: 3.0,
		Ch.B_FOOT_X: -9.5, Ch.B_FOOT_PITCH: 0.5, Ch.F_FOOT_X: 17.0, Ch.F_FOOT_PITCH: -0.1,
		Ch.F_ARM: 1.5, Ch.F_FORE: 0.22, Ch.WEAPON: 0.45, Ch.B_ARM: -1.0, Ch.B_FORE: 0.7,
	}), RigKey.Ease.IN))
	keys.append(RigKey.at(0.34, RigPose.derive(n, {
		Ch.LEAN: 0.52, Ch.HEAD_TILT: -0.22, Ch.PELVIS_X: 6.5, Ch.HIP_H: 28.5, Ch.SHOULDER_X: 3.4,
		Ch.B_FOOT_X: -9.5, Ch.B_FOOT_PITCH: 0.5, Ch.F_FOOT_X: 17.0, Ch.F_FOOT_PITCH: -0.1,
		Ch.F_ARM: 1.2, Ch.F_FORE: 0.15, Ch.WEAPON: 0.95, Ch.B_ARM: -1.1, Ch.B_FORE: 0.75,
	}), RigKey.Ease.OUT))
	keys.append(RigKey.at(ATTACK_DURATION, n, RigKey.Ease.IN_OUT))
	return keys


static func _cast_track(class_id: StringName) -> Array[RigKey]:
	var n: RigPose = idle(class_id, 0.0)
	var keys: Array[RigKey] = []
	keys.append(RigKey.at(0.0, n))
	keys.append(RigKey.at(0.24, RigPose.derive(n, {
		Ch.LEAN: -0.12, Ch.HEAD_TILT: -0.14, Ch.PELVIS_X: -1.0, Ch.HIP_H: 33.6, Ch.SHOULDER_Y: -0.8,
		Ch.B_FOOT_X: -8.0, Ch.F_FOOT_X: 6.0,
		Ch.F_ARM: 2.35, Ch.F_FORE: 0.95, Ch.WEAPON: -1.95, Ch.B_ARM: 2.5, Ch.B_FORE: 0.5,
	}), RigKey.Ease.OUT))
	keys.append(RigKey.at(0.34, RigPose.derive(n, {
		Ch.LEAN: 0.30, Ch.HEAD_TILT: -0.12, Ch.PELVIS_X: 2.0, Ch.HIP_H: 31.9, Ch.SHOULDER_X: 2.0,
		Ch.B_FOOT_X: -9.0, Ch.F_FOOT_X: 10.5,
		Ch.F_ARM: 1.35, Ch.F_FORE: 0.28, Ch.WEAPON: -0.22, Ch.B_ARM: 1.55, Ch.B_FORE: 0.25,
	}), RigKey.Ease.IN))
	keys.append(RigKey.at(0.54, RigPose.derive(n, {
		Ch.LEAN: 0.22, Ch.HEAD_TILT: -0.08, Ch.PELVIS_X: 1.5, Ch.HIP_H: 32.4, Ch.SHOULDER_X: 1.4,
		Ch.B_FOOT_X: -8.0, Ch.F_FOOT_X: 9.5,
		Ch.F_ARM: 1.15, Ch.F_FORE: 0.4, Ch.WEAPON: -0.45, Ch.B_ARM: 1.2, Ch.B_FORE: 0.4,
	}), RigKey.Ease.OUT))
	keys.append(RigKey.at(CAST_DURATION, n, RigKey.Ease.IN_OUT))
	return keys


static func _hurt_track(class_id: StringName) -> Array[RigKey]:
	var n: RigPose = idle(class_id, 0.0)
	var keys: Array[RigKey] = []
	keys.append(RigKey.at(0.0, n))
	keys.append(RigKey.at(0.07, RigPose.derive(n, {
		Ch.LEAN: -0.36, Ch.HEAD_TILT: -0.32, Ch.PELVIS_X: -5.0, Ch.HIP_H: 33.4, Ch.SHOULDER_X: -2.0,
		Ch.B_FOOT_X: -12.0, Ch.F_FOOT_X: 2.0, Ch.F_FOOT_PITCH: -0.35,
		Ch.F_ARM: 0.1, Ch.F_FORE: 1.0, Ch.B_ARM: 1.5, Ch.B_FORE: 0.5,
		Ch.WEAPON: n.v[Ch.WEAPON] - 0.55,
	}), RigKey.Ease.OUT))
	keys.append(RigKey.at(0.17, RigPose.derive(n, {
		Ch.LEAN: -0.26, Ch.HEAD_TILT: -0.2, Ch.PELVIS_X: -3.5, Ch.HIP_H: 33.7, Ch.SHOULDER_X: -1.2,
		Ch.B_FOOT_X: -11.0, Ch.F_FOOT_X: 2.5,
		Ch.F_ARM: 0.25, Ch.F_FORE: 1.2, Ch.B_ARM: 1.0, Ch.B_FORE: 0.6,
		Ch.WEAPON: n.v[Ch.WEAPON] - 0.3,
	}), RigKey.Ease.OUT))
	keys.append(RigKey.at(HURT_DURATION, n, RigKey.Ease.IN_OUT))
	return keys


static func _death_track(class_id: StringName) -> Array[RigKey]:
	var n: RigPose = idle(class_id, 0.0)
	var keys: Array[RigKey] = []
	keys.append(RigKey.at(0.0, n))
	keys.append(RigKey.at(0.12, RigPose.derive(n, {
		Ch.LEAN: -0.5, Ch.HEAD_TILT: -0.4, Ch.PELVIS_X: -5.0, Ch.HIP_H: 31.8, Ch.SHOULDER_X: -2.5,
		Ch.B_FOOT_X: -13.0, Ch.F_FOOT_X: 1.5, Ch.F_FOOT_PITCH: -0.4,
		Ch.F_ARM: 0.0, Ch.F_FORE: 0.9, Ch.B_ARM: 1.7, Ch.B_FORE: 0.4,
		Ch.WEAPON: n.v[Ch.WEAPON] - 0.7,
	}), RigKey.Ease.OUT))
	keys.append(RigKey.at(0.45, RigPose.derive(n, {
		Ch.LEAN: -0.95, Ch.HEAD_TILT: -0.5, Ch.PELVIS_X: -11.0, Ch.HIP_H: 21.0, Ch.SHOULDER_X: -2.5,
		Ch.B_FOOT_X: -16.0, Ch.B_FOOT_LIFT: 0.0, Ch.B_FOOT_PITCH: 0.2,
		Ch.F_FOOT_X: 5.0, Ch.F_FOOT_PITCH: -0.3,
		Ch.F_ARM: 1.95, Ch.F_FORE: 0.5, Ch.B_ARM: 2.3, Ch.B_FORE: 0.3,
		Ch.WEAPON: 0.9,
	}), RigKey.Ease.IN))
	keys.append(RigKey.at(0.80, RigPose.derive(n, {
		Ch.LEAN: -1.46, Ch.HEAD_TILT: 0.15, Ch.PELVIS_X: -15.0, Ch.HIP_H: 5.8, Ch.SHOULDER_X: 0.0, Ch.SHOULDER_Y: 0.0,
		Ch.B_FOOT_X: 9.0, Ch.B_FOOT_LIFT: 2.5, Ch.B_FOOT_PITCH: -0.2,
		Ch.F_FOOT_X: 16.0, Ch.F_FOOT_LIFT: 4.0, Ch.F_FOOT_PITCH: -0.3,
		Ch.F_ARM: -1.2, Ch.F_FORE: 0.2, Ch.B_ARM: 1.05, Ch.B_FORE: 0.3,
		Ch.WEAPON: 3.3,
	}), RigKey.Ease.IN))
	keys.append(RigKey.at(DEATH_DURATION, RigPose.derive(n, {
		Ch.LEAN: -1.5, Ch.HEAD_TILT: 0.1, Ch.PELVIS_X: -15.5, Ch.HIP_H: 5.2, Ch.SHOULDER_X: 0.0, Ch.SHOULDER_Y: 0.0,
		Ch.B_FOOT_X: 9.5, Ch.B_FOOT_LIFT: 1.5, Ch.B_FOOT_PITCH: -0.2,
		Ch.F_FOOT_X: 16.5, Ch.F_FOOT_LIFT: 3.0, Ch.F_FOOT_PITCH: -0.3,
		Ch.F_ARM: -1.25, Ch.F_FORE: 0.15, Ch.B_ARM: 1.1, Ch.B_FORE: 0.25,
		Ch.WEAPON: PI + 0.02,
	}), RigKey.Ease.OUT))
	_settle_weapon(keys)
	return keys


## The weapon channel is the absolute blade angle, so a plain lerp from "raised" to "on the ground"
## swings the blade through the floor. Keep the tip above the ground while the hand drops: the
## blade trails back and flat, bounces once and comes to rest with its tip touching the floor.
static func _settle_weapon(keys: Array[RigKey]) -> void:
	var track: Array[RigKey] = keys.duplicate()
	for entry: Array in [[0.6, 2.2], [0.7, 3.55], [0.9, PI + 0.07]]:
		var pose: RigPose = RigKey.sample(track, float(entry[0]))
		pose.v[Ch.WEAPON] = float(entry[1])
		keys.append(RigKey.at(float(entry[0]), pose, RigKey.Ease.LINEAR))
	keys.sort_custom(func(x: RigKey, y: RigKey) -> bool: return x.t < y.t)
