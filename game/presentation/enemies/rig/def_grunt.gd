class_name EnemyDefGrunt
extends EnemyDef
## Grunt: a hunched brawler. Forward-slung head sunk between a humped, spiked back, long dangling
## arms and a chipped slab cleaver. Mid-size, shambling.

const SKIN: Color = Color("57457a")
const SKIN_FAR: Color = Color("33284d")
const RAG: Color = Color("2a2030")
const RIM: Color = Color("b79cf0")
const STEEL: Color = Color("9a94aa")
const STEEL_DARK: Color = Color("4b4658")
const SOLE: float = 4.5
const SH := Vector2(12.0, -23.0)


func id() -> StringName:
	return &"grunt"


func clips() -> Array[Dictionary]:
	return [
		{"name": &"idle", "length": IDLE_LENGTH, "loop": true, "keys": 48},
		{"name": &"walk", "length": WALK_LENGTH, "loop": true, "keys": 100},
		{"name": &"attack", "length": 0.5, "loop": false, "keys": 30},
		{"name": &"hurt", "length": 0.26, "loop": false, "keys": 16},
		{"name": &"death", "length": 0.8, "loop": false, "keys": 40},
	]


func build() -> EnemyRig:
	start(&"grunt", "Grunt")
	root.bar_width = 38.0
	root.shadow_radius = Vector2(25.0, 6.5)
	root.cycle_length = 30.0
	root.duty = 0.6
	root.lift = 6.0
	root.leg_phases = PackedFloat32Array([0.0, 0.5])
	root.leg_rest_x = PackedFloat32Array([-6.0, 0.0])
	var body: EnemyPart = joint(root, "Body", Vector2.ZERO, "pr")
	var pelvis: EnemyPart = poly(body, "Pelvis", Vector2(-3.0, -29.0), pv([-8, -3, 10, -3, 12, 12, 2, 9, -3, 14, -9, 8]), RAG, RIM.darkened(0.45), "pr")
	for s: String in ["Back", "Front"]:
		var col: Color = SKIN_FAR if s == "Back" else SKIN
		var thigh: EnemyPart = limb(pelvis, s + "Thigh", Vector2(0.0, 1.0), 16.0, 8.5, 7.0, col, RIM)
		var calf: EnemyPart = limb(thigh, s + "Calf", Vector2(0.0, 16.0), 17.0, 7.0, 6.0, col, RIM)
		poly(calf, s + "Foot", Vector2(0.0, 17.0), pv([-5, -2, 3, -3, 10, 1, 9, SOLE, -5, SOLE]), col.darkened(0.15), RIM)
	var torso: EnemyPart = poly(pelvis, "Torso", Vector2.ZERO, pv([-8, 1, -8, -9, -5, -24, 4, -32, 17, -30, 22, -22, 21, -9, 11, -1]), SKIN, RIM)
	var shoulders: EnemyPart = joint(torso, "Shoulders", SH, "r")
	var back_arm: EnemyPart = limb(shoulders, "BackArm", Vector2(-5.0, 1.0), 17.0, 7.2, 6.4, SKIN_FAR, RIM, "r", true)
	var back_fore: EnemyPart = limb(back_arm, "BackFore", Vector2(0.0, 17.0), 18.0, 6.4, 5.6, SKIN_FAR, RIM)
	poly(back_fore, "BackFist", Vector2(0.0, 18.0), pv([-3, -3, 4, -2, 5, 5, -2, 5]), SKIN_FAR, RIM)
	for k in 3:
		poly(shoulders, "Spike%d" % k, Vector2(-16.0 + k * 7.5, 3.0 - k * 5.5), pv([0, 0, -7, -9 - k, 2, -3]), STEEL_DARK, RIM, "")
	stroke(torso, "Ribs", pv([-2, -15, 10, -11, 19, -21]), 1.6, SKIN_FAR)
	var head: EnemyPart = disc(shoulders, "Head", Vector2(10.0, -5.0), 8.2, SKIN, RIM)
	poly(head, "Jaw", Vector2.ZERO, pv([-1, 3, 8, 2, 10, 9, 3, 10]), SKIN, RIM, "")
	poly(head, "Tooth", Vector2.ZERO, pv([1.5, 7, 3, 3.5, 4.5, 7]), Color("eee6d8"), Color(0, 0, 0, 0), "")
	poly(head, "Horn", Vector2.ZERO, pv([-3, -6, -1, -14, 3, -7]), STEEL_DARK, RIM, "")
	eye(head, "Eye", Vector2(4.0, -2.0), 3.0)
	stroke(head, "Brow", pv([0.5, -5.8, 7.5, -3.5]), 2.0, VoidTokens.OUTLINE)
	var front_arm: EnemyPart = limb(shoulders, "FrontArm", Vector2(2.0, 2.0), 17.0, 7.2, 6.4, SKIN, RIM)
	var front_fore: EnemyPart = limb(front_arm, "FrontFore", Vector2(0.0, 17.0), 18.0, 6.4, 5.6, SKIN, RIM)
	var cleaver: EnemyPart = joint(front_fore, "Cleaver", Vector2(0.0, 18.0), "r")
	limb(cleaver, "Handle", Vector2(0.0, -3.0), 13.0, 3.6, 3.6, STEEL_DARK)
	poly(cleaver, "Blade", Vector2.ZERO, pv([3, 7, 6, 14, 7, 26, -2, 28, -6, 23, -3.5, 18, -6.5, 12.5, -3.5, 7]), STEEL, Color("e6e0f2"), "")
	stroke(cleaver, "Edge", pv([4, 15, 5, 25]), 1.1, Color("f3eefa"))
	var feet: Array[NodePath] = []
	for s: String in ["Back", "Front"]:
		feet.append(root.get_path_to(node(s + "Foot")))
	return finish(feet)


func pose(clip: StringName, t: float) -> void:
	reset_rest()
	match clip:
		&"idle":
			_idle(t / IDLE_LENGTH)
		&"walk":
			_walk(t / WALK_LENGTH)
		&"attack":
			_attack(t / 0.5)
		&"hurt":
			_hurt(t / 0.26)
		&"death":
			_death(t / 0.8)


func _apply(bob: float, lean: float, head: float, arm_n: float, fore_n: float, arm_f: float, fore_f: float, cleaver: float, feet: Array[Vector2]) -> void:
	shift("Pelvis", Vector2(0.0, bob))
	rot("Torso", lean)
	rot("Shoulders", 0.0)
	rot("Head", head)
	rot("FrontArm", along(arm_n))
	rot("FrontFore", fore_n - arm_n)
	rot("Cleaver", cleaver)
	rot("BackArm", along(arm_f))
	rot("BackFore", fore_f - arm_f)
	leg("BackThigh", "BackCalf", "BackFoot", feet[0], Vector2(1.0, -0.1))
	leg("FrontThigh", "FrontCalf", "FrontFoot", feet[1], Vector2(1.0, -0.1))


func _stance() -> Array[Vector2]:
	return [Vector2(root.leg_rest_x[0], -SOLE), Vector2(root.leg_rest_x[1], -SOLE)]


func _idle(u: float) -> void:
	var a: float = u * TAU
	var breathe: float = sin(a * 2.0)
	_apply(breathe * 0.8, 0.05 + breathe * 0.02, breathe * 0.03, 1.15 + 0.05 * sin(a * 2.0), 1.9 - 0.05 * sin(a * 2.0), 1.1 + 0.05 * sin(a * 2.0), 1.9, 0.55, _stance())


func _walk(u: float) -> void:
	var a: float = u * TAU
	var step: float = sin(a)
	var feet: Array[Vector2] = []
	for i in 2:
		var g: Vector2 = gait(i, u)
		feet.append(Vector2(root.leg_rest_x[i] + g.x, -SOLE - g.y))
	var sway: float = step * 0.35
	_apply(-absf(step) * 2.2, 0.08 + 0.03 * sin(a * 2.0), sin(a * 2.0) * 0.04, 1.15 + sway, 1.9 + sway * 0.5, 1.1 - sway, 1.9 - sway * 0.5, 0.55, feet)


func _attack(u: float) -> void:
	var a_w: float = smoothstep(0.0, 0.1, u) * (1.0 - smoothstep(0.5, 1.0, u))
	var swing: float = smoothstep(0.06, 0.34, u)
	var wave: float = sin(PI * u)
	move("Body", Vector2(wave * 9.0, 0.0))
	var up: float = lerpf(1.15, lerpf(-2.35, 0.55, swing), a_w)
	var fo: float = lerpf(1.9, lerpf(-1.3, 0.4, swing), a_w)
	_apply(a_w * swing * 3.0, 0.05 + a_w * (swing * 0.45 - 0.2), a_w * swing * 0.12, up, fo, 1.1 + a_w * 0.3, 1.9, 0.55, _stance())


func _hurt(u: float) -> void:
	var k: float = 1.0 - u
	_apply(k * 1.5, 0.05 - 0.28 * k, -0.25 * k, 1.15 - 0.4 * k, 1.9 - 0.2 * k, 1.1 + 0.5 * k, 1.9, 0.55, _stance())
	move("Body", Vector2(-4.5 * k, 0.0))
	rot("Body", -0.09 * k)


func _death(u: float) -> void:
	var fall: float = smoothstep(0.0, 1.0, u)
	_apply(1.0 * fall, 0.05 - 0.4 * fall, -0.5 * fall, 1.15 + 0.6 * fall, 1.9 - 0.7 * fall, 1.1 + 0.9 * fall, 1.9, 0.55 + 0.4 * fall, _stance())
	rot("Body", -1.45 * fall)
	move("Body", Vector2(0.0, 2.8 * fall))
