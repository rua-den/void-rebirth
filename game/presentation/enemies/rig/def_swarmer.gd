class_name EnemyDefSwarmer
extends EnemyDef
## Swarmer: a small, quick winged imp. Round body, one huge eye, snapping jaw, two flapping bat
## wings, a hooked tail and two clawed running legs. Wide and light, nothing like the Grunt.

const SKIN: Color = Color("7c3fb0")
const SKIN_FAR: Color = Color("4e2878")
const BELLY: Color = Color("c58ae6")
const WING: Color = Color("5c2d8c")
const WING_FAR: Color = Color("3d1d63")
const RIM: Color = Color("e0b4ff")
const CLAW: Color = Color("f0e2ff")
const LEG: float = 10.5
const IDLE_T: float = 1.2


func id() -> StringName:
	return &"swarmer"


func clips() -> Array[Dictionary]:
	return [
		{"name": &"idle", "length": IDLE_T, "loop": true, "keys": 60},
		{"name": &"walk", "length": WALK_LENGTH, "loop": true, "keys": 100},
		{"name": &"attack", "length": 0.3, "loop": false, "keys": 24},
		{"name": &"hurt", "length": 0.26, "loop": false, "keys": 16},
		{"name": &"death", "length": 0.55, "loop": false, "keys": 32},
	]


func build() -> EnemyRig:
	start(&"swarmer", "Swarmer")
	root.bar_width = 30.0
	root.shadow_radius = Vector2(24.0, 5.5)
	root.cycle_length = 22.0
	root.duty = 0.55
	root.lift = 9.0
	root.leg_phases = PackedFloat32Array([0.0, 0.5])
	root.leg_rest_x = PackedFloat32Array([1.0, 6.0])
	var body: EnemyPart = joint(root, "Body", Vector2.ZERO, "pr")
	var pelvis: EnemyPart = joint(body, "Pelvis", Vector2(0.0, -18.0), "pr")
	for leg_def: Array in [["Back", -2.0, SKIN_FAR], ["Front", 3.0, SKIN]]:
		var s: String = leg_def[0]
		var col: Color = leg_def[2]
		var thigh: EnemyPart = limb(pelvis, s + "Thigh", Vector2(leg_def[1], 0.0), LEG, 6.4, 5.4, col, RIM)
		var calf: EnemyPart = limb(thigh, s + "Calf", Vector2(0.0, LEG), LEG, 5.4, 4.2, col, RIM)
		poly(calf, s + "Foot", Vector2(0.0, LEG), pv([-2, -2, 4, -2.5, 9, 0.5, 8, 3.2, -3, 3.2]), CLAW.darkened(0.12), RIM)
	var torso: EnemyPart = poly(pelvis, "Torso", Vector2.ZERO, pv([
		-10, 2, -14, -6, -13, -15, -6, -21, 5, -22, 12, -16, 13, -7, 10, 0, 1, 3,
	]), SKIN, RIM)
	poly(torso, "BackWing", Vector2(-3.0, -17.0), pv([0, 0, -8, -7, -22, -11, -38, -11, -31, -5, -37, 0, -27, 1, -29, 7, -17, 4, -9, 6]), WING_FAR, RIM.darkened(0.3), "r", true)
	var tail1: EnemyPart = limb(torso, "Tail1", Vector2(-9.0, -4.0), 10.0, 5.0, 3.4, SKIN_FAR, RIM, "r", true)
	var tail2: EnemyPart = limb(tail1, "Tail2", Vector2(0.0, 10.0), 9.0, 3.4, 2.4, SKIN_FAR, RIM)
	poly(tail2, "Stinger", Vector2(0.0, 9.0), pv([-2.4, 0, 2.4, 0, 0.4, 9]), CLAW, Color.WHITE)
	var back_arm: EnemyPart = limb(torso, "BackArm", Vector2(5.0, -10.0), 7.0, 3.6, 3.0, SKIN_FAR, RIM, "r", true)
	var back_fore: EnemyPart = limb(back_arm, "BackFore", Vector2(0.0, 7.0), 7.0, 3.0, 2.6, SKIN_FAR, RIM)
	poly(back_fore, "BackClaw", Vector2(0.0, 7.0), pv([-2.4, -1, 2.4, -1, 1.4, 6, 0, 4, -1.4, 6]), CLAW.darkened(0.15), RIM)
	poly(torso, "Belly", Vector2.ZERO, pv([-4, 1, 8, -1, 11, -8, 6, -14, -4, -9]), BELLY, Color(0, 0, 0, 0), "")
	var head: EnemyPart = disc(torso, "Head", Vector2(11.0, -15.0), 10.0, SKIN, RIM)
	poly(head, "EarBack", Vector2.ZERO, pv([-6, -7, -9, -14.5, 0, -9]), SKIN, RIM, "")
	poly(head, "EarFront", Vector2.ZERO, pv([1, -9, 3, -15.5, 7, -7]), SKIN, RIM, "")
	poly(head, "Snout", Vector2.ZERO, pv([4, -4, 17, -1, 18, 4, 5, 6]), SKIN, RIM, "")
	poly(head, "Jaw", Vector2(2.0, 3.5), pv([0, 0, 14, 1, 13, 5, 3, 6.5]), SKIN_FAR, RIM, "r")
	poly(head, "Fangs", Vector2.ZERO, pv([8, 3.8, 9.6, 8.6, 11.2, 3.8]), CLAW, Color.WHITE, "")
	eye(head, "Eye", Vector2(3.5, -2.0), 5.6)
	var front_arm: EnemyPart = limb(torso, "FrontArm", Vector2(6.0, -9.0), 7.0, 3.8, 3.2, SKIN, RIM)
	var front_fore: EnemyPart = limb(front_arm, "FrontFore", Vector2(0.0, 7.0), 7.0, 3.2, 2.8, SKIN, RIM)
	poly(front_fore, "FrontClaw", Vector2(0.0, 7.0), pv([-2.6, -1, 2.6, -1, 1.6, 6.5, 0, 4.2, -1.6, 6.5]), CLAW, RIM)
	poly(torso, "FrontWing", Vector2(-1.0, -17.0), pv([0, 0, -8, -7, -22, -11, -38, -11, -31, -5, -37, 0, -27, 1, -29, 7, -17, 4, -9, 6]), WING, RIM)
	stroke(node("FrontWing"), "WingBone", pv([0, 0, -12, -7, -38, -11]), 1.6, RIM.darkened(0.25))
	var feet: Array[NodePath] = []
	for s: String in ["Back", "Front"]:
		feet.append(root.get_path_to(node(s + "Foot")))
	return finish(feet)


func pose(clip: StringName, t: float) -> void:
	reset_rest()
	match clip:
		&"idle":
			_idle(t / IDLE_T)
		&"walk":
			_walk(t / WALK_LENGTH)
		&"attack":
			_attack(t / 0.3)
		&"hurt":
			_hurt(t / 0.26)
		&"death":
			_death(t / 0.55)


# One pose is built from a few scalars; the clips only differ in how they drive them.
func _apply(bob: float, lean: float, head: float, jaw: float, flap: float, tail: float, arm: float, fore: float, feet: Array[Vector2]) -> void:
	shift("Pelvis", Vector2(0.0, bob))
	rot("Torso", lean)
	rot("Head", head)
	rot("Jaw", jaw)
	rot("FrontWing", flap)
	rot("BackWing", flap * 0.8 - 0.12)
	rot("Tail1", 1.85 + tail)
	rot("Tail2", 0.55 + tail * 0.8)
	rot("Stinger", 0.8 + tail * 0.6)
	rot("FrontArm", along(arm))
	rot("FrontFore", fore)
	rot("BackArm", along(arm + 0.5))
	rot("BackFore", fore * 0.8)
	leg("BackThigh", "BackCalf", "BackFoot", feet[0], Vector2(1.0, -0.2))
	leg("FrontThigh", "FrontCalf", "FrontFoot", feet[1], Vector2(1.0, -0.2))


func _stance(shift_x: float = 0.0, lift0: float = 0.0, lift1: float = 0.0) -> Array[Vector2]:
	var rest: PackedFloat32Array = root.leg_rest_x
	return [Vector2(rest[0] + shift_x, -2.6 - lift0), Vector2(rest[1] + shift_x, -2.6 - lift1)]


func _idle(u: float) -> void:
	var a: float = u * TAU
	var flap: float = -0.05 + sin(a * 6.0) * 0.5
	_apply(sin(a) * 0.8 - sin(a * 6.0) * 0.5, sin(a) * 0.03, sin(a * 2.0) * 0.05, 0.12 + 0.1 * sin(a * 6.0), flap, sin(a * 2.0) * 0.18, 1.1 + sin(a) * 0.06, 0.6, _stance())


func _walk(u: float) -> void:
	var a: float = u * TAU
	var feet: Array[Vector2] = []
	for i in 2:
		var g: Vector2 = gait(i, u)
		feet.append(Vector2(root.leg_rest_x[i] + g.x, -2.6 - g.y))
	var hop: float = -absf(sin(a)) * 2.0
	var flap: float = 0.1 + sin(a * 2.0 + 0.8) * 0.6
	_apply(hop, 0.12 + sin(a * 2.0) * 0.04, 0.06, 0.3 + 0.2 * sin(a * 2.0), flap, sin(a * 2.0 + 1.0) * 0.3, 0.9 + sin(a) * 0.5, 0.7, feet)


func _attack(u: float) -> void:
	# wind-up crouch and wings up, then a lunging bite with a claw swipe, then recover.
	var wind: float = smoothstep(0.0, 0.3, u) * (1.0 - smoothstep(0.3, 0.5, u))
	var strike: float = smoothstep(0.3, 0.5, u) * (1.0 - smoothstep(0.72, 1.0, u))
	var feet: Array[Vector2] = _stance(-strike * 4.0)
	move("Body", Vector2(strike * 11.0, 0.0))
	_apply(wind * 2.5 + strike * 1.5, -0.25 * wind + 0.3 * strike, -0.2 * wind + 0.2 * strike, 0.05 + 0.95 * strike, 0.18 + wind * 0.85 - strike * 0.5, 0.5 * wind - 0.5 * strike, 1.1 - wind * 1.4 + strike * 0.5, 0.6 + 0.4 * strike, feet)


func _hurt(u: float) -> void:
	var k: float = env(u, 0.2, 0.5)
	var feet: Array[Vector2] = _stance()
	_apply(k * 1.5, -0.35 * k, -0.4 * k, 0.5 * k, 0.9 * k, 0.5 * k, 1.1 - k * 0.4, 0.6, feet)
	move("Body", Vector2(-4.0 * k, 0.0))
	rot("Body", -0.09 * k)


func _death(u: float) -> void:
	var fall: float = smoothstep(0.0, 1.0, u)
	var feet: Array[Vector2] = _stance()
	_apply(2.0 * fall, -0.4 * fall, -0.5 * fall, 0.6 * fall, -0.2 + 0.5 * (1.0 - fall), 0.8 * fall, 1.5, 0.3, feet)
	rot("Body", -2.6 * fall)
	move("Body", Vector2(-4.0 * fall, 1.8 * fall))
