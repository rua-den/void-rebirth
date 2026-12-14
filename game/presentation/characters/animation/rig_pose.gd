class_name RigPose
extends RefCounted
## One full-body pose as a flat channel vector. Arm and weapon channels are ABSOLUTE angles in the
## rig-local frame so a torso lean never drags the weapon around; foot channels are ground targets.
## Arm angles: 0 = hanging down, PI/2 = pointing forward, PI = straight up (forward-positive).
## WEAPON is the weapon axis rotation (Godot convention, weapon drawn along +X): -PI/2 is up.

enum Ch {
	LEAN, HEAD_TILT, PELVIS_X, HIP_H, SHOULDER_X, SHOULDER_Y,
	B_FOOT_X, B_FOOT_LIFT, B_FOOT_PITCH, F_FOOT_X, F_FOOT_LIFT, F_FOOT_PITCH,
	F_ARM, F_FORE, B_ARM, B_FORE, WEAPON, COUNT,
}

var v: PackedFloat64Array = PackedFloat64Array()


func _init() -> void:
	v.resize(Ch.COUNT)


func get_ch(channel: int) -> float:
	return v[channel]


func set_ch(channel: int, value: float) -> RigPose:
	v[channel] = value
	return self


func duplicate_pose() -> RigPose:
	var copy := RigPose.new()
	copy.v = v.duplicate()
	return copy


## Copy of `base` with the given channel overrides ({Ch: float}).
static func derive(base: RigPose, overrides: Dictionary) -> RigPose:
	var pose := base.duplicate_pose()
	for channel: int in overrides:
		pose.v[channel] = float(overrides[channel])
	return pose


static func mix(a: RigPose, b: RigPose, weight: float) -> RigPose:
	var pose := RigPose.new()
	var w: float = clampf(weight, 0.0, 1.0)
	for i: int in Ch.COUNT:
		pose.v[i] = lerpf(a.v[i], b.v[i], w)
	return pose


func is_finite_pose() -> bool:
	for value: float in v:
		if not is_finite(value):
			return false
	return true
