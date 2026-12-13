class_name RigKey
extends RefCounted
## One keyframe of an action track: pose reached at time `t` using `ease` on the way in.

enum Ease { LINEAR, OUT, IN, IN_OUT }

var t: float = 0.0
var pose: RigPose
var ease: int = Ease.IN_OUT


static func at(p_t: float, p_pose: RigPose, p_ease: int = Ease.IN_OUT) -> RigKey:
	var key := RigKey.new()
	key.t = p_t
	key.pose = p_pose
	key.ease = p_ease
	return key


static func sample(track: Array[RigKey], time: float) -> RigPose:
	if track.is_empty():
		return RigPose.new()
	if time <= track[0].t:
		return track[0].pose.duplicate_pose()
	for i: int in range(1, track.size()):
		var next: RigKey = track[i]
		if time <= next.t:
			var previous: RigKey = track[i - 1]
			var span: float = maxf(0.0001, next.t - previous.t)
			var u: float = clampf((time - previous.t) / span, 0.0, 1.0)
			return RigPose.mix(previous.pose, next.pose, _shape(u, next.ease))
	return track[track.size() - 1].pose.duplicate_pose()


static func _shape(u: float, mode: int) -> float:
	match mode:
		Ease.OUT:
			return 1.0 - (1.0 - u) * (1.0 - u)
		Ease.IN:
			return u * u
		Ease.IN_OUT:
			return u * u * (3.0 - 2.0 * u)
	return u
