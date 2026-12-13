class_name RigIK
extends RefCounted
## Authoring-time pose solver: turns a RigPose channel vector into joint transforms (two-bone leg
## IK against ground targets, absolute arm/weapon angles). Used by the scene baker to key the
## rig animations; the runtime reads the baked animations and never calls this.

const Ch = RigPose.Ch


static func apply(nodes: RigNodes, pose: RigPose) -> void:
	var px: float = pose.v[Ch.PELVIS_X]
	var feet: Dictionary[StringName, Vector2] = {
		&"Back": Vector2(pose.v[Ch.B_FOOT_X], -(RigSpec.ANKLE_H + maxf(0.0, pose.v[Ch.B_FOOT_LIFT]))),
		&"Front": Vector2(pose.v[Ch.F_FOOT_X], -(RigSpec.ANKLE_H + maxf(0.0, pose.v[Ch.F_FOOT_LIFT]))),
	}
	# Keep both ankle targets reachable: the pelvis never rises above what the legs allow.
	var hip_h: float = pose.v[Ch.HIP_H]
	for side: StringName in feet:
		var target: Vector2 = feet[side]
		var dx: float = target.x - px
		var reach_sq: float = RigSpec.MAX_REACH * RigSpec.MAX_REACH - dx * dx
		hip_h = minf(hip_h, -target.y + sqrt(maxf(0.0, reach_sq)))
	nodes.pelvis.position = Vector2(px, -hip_h)
	_solve_leg(nodes, &"Back", feet[&"Back"], pose.v[Ch.B_FOOT_PITCH])
	_solve_leg(nodes, &"Front", feet[&"Front"], pose.v[Ch.F_FOOT_PITCH])
	var lean: float = pose.v[Ch.LEAN]
	nodes.torso.rotation = lean
	nodes.neck.rotation = pose.v[Ch.HEAD_TILT]
	var sx: float = pose.v[Ch.SHOULDER_X]
	var sy: float = pose.v[Ch.SHOULDER_Y]
	nodes.upper[&"Front"].position = Vector2(sx, sy)
	nodes.upper[&"Back"].position = Vector2(-sx * 0.7, sy)
	nodes.upper[&"Front"].rotation = -pose.v[Ch.F_ARM] - lean
	nodes.fore[&"Front"].rotation = -pose.v[Ch.F_FORE]
	nodes.upper[&"Back"].rotation = -pose.v[Ch.B_ARM] - lean
	nodes.fore[&"Back"].rotation = -pose.v[Ch.B_FORE]
	nodes.weapon_anchor.rotation = pose.v[Ch.WEAPON] + pose.v[Ch.F_ARM] + pose.v[Ch.F_FORE]


static func _solve_leg(nodes: RigNodes, side: StringName, ankle: Vector2, pitch: float) -> void:
	var hip: Vector2 = nodes.pelvis.position
	var to_ankle: Vector2 = ankle - hip
	var reach: float = clampf(to_ankle.length(), 0.5, RigSpec.MAX_REACH)
	var line_rot: float = atan2(-to_ankle.x, to_ankle.y)
	var cos_a: float = clampf((RigSpec.THIGH * RigSpec.THIGH + reach * reach - RigSpec.SHIN * RigSpec.SHIN) / (2.0 * RigSpec.THIGH * reach), -1.0, 1.0)
	var thigh_rot: float = line_rot - acos(cos_a)
	var knee: Vector2 = Vector2(-sin(thigh_rot), cos(thigh_rot)) * RigSpec.THIGH
	var shin_vec: Vector2 = to_ankle.normalized() * reach - knee
	var shin_rot: float = atan2(-shin_vec.x, shin_vec.y)
	nodes.thigh[side].rotation = thigh_rot
	nodes.calf[side].rotation = shin_rot - thigh_rot
	nodes.foot[side].rotation = pitch - shin_rot
