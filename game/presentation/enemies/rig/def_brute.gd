class_name EnemyDefBrute
extends EnemyDef
## Brute: a heavy, slow bruiser with a clean silhouette: a clear head above broad armoured
## shoulders, a barrel torso, two thick pillar legs, and two huge arms ending in big fists (one
## carried forward, one back) so nothing overlaps the belly.

const HIDE: Color = Color("6b3a68")
const HIDE_DARK: Color = Color("3b2140")
const HIDE_LIGHT: Color = Color("85507f")
const PLATE: Color = Color("575069")
const PLATE_DARK: Color = Color("3a3548")
const BONE: Color = Color("eadfca")
const RIM: Color = Color("d6a6f0")
const SOLE: float = 7.0
const L: float = 25.0
const ARM: float = 30.0


func id() -> StringName:
	return &"brute"


func clips() -> Array[Dictionary]:
	return [
		{"name": &"idle", "length": IDLE_LENGTH, "loop": true, "keys": 48},
		{"name": &"walk", "length": WALK_LENGTH, "loop": true, "keys": 100},
		{"name": &"attack", "length": 0.85, "loop": false, "keys": 51},
		{"name": &"hurt", "length": 0.26, "loop": false, "keys": 16},
		{"name": &"death", "length": 1.1, "loop": false, "keys": 55},
	]


func build() -> EnemyRig:
	start(&"brute", "Brute")
	root.bar_width = 58.0
	root.shadow_radius = Vector2(48.0, 10.0)
	root.cycle_length = 50.0
	root.duty = 0.66
	root.lift = 8.0
	root.leg_phases = PackedFloat32Array([0.0, 0.5])
	root.leg_rest_x = PackedFloat32Array([-8.0, 8.0])
	var body: EnemyPart = joint(root, "Body", Vector2.ZERO, "pr")
	var pelvis: EnemyPart = joint(body, "Pelvis", Vector2(0.0, -49.0), "pr")
	for s: String in ["Back", "Front"]:
		var col: Color = HIDE_DARK if s == "Back" else HIDE
		var hx: float = -8.0 if s == "Back" else 8.0
		var thigh: EnemyPart = limb(pelvis, s + "Thigh", Vector2(hx, 0.0), L, 21.0, 18.0, col, RIM)
		var calf: EnemyPart = limb(thigh, s + "Calf", Vector2(0.0, L), L, 18.0, 15.0, col, RIM)
		poly(calf, s + "Foot", Vector2(0.0, L), pv([-9, -5, 8, -6, 20, 0, 19, SOLE, -10, SOLE]), col.darkened(0.2), RIM)
	var torso: EnemyPart = poly(pelvis, "Torso", Vector2.ZERO, pv([
		-17, 0, -24, -18, -34, -36, -30, -46, -10, -51, 12, -51, 30, -45, 34, -36, 31, -20, 28, -8, 23, 3, 8, 6, -8, 5,
	]), HIDE, RIM)
	_arm(torso, "Back", Vector2(-25.0, -40.0), HIDE_DARK, true)
	poly(torso, "ChestPlate", Vector2.ZERO, pv([-14, -12, -19, -33, -7, -45, 12, -45, 26, -34, 23, -14, 6, -6]), Color("4c4463"), RIM)
	stroke(torso, "ChestSeam", pv([4, -44, 4, -8]), 1.8, PLATE_DARK)
	poly(torso, "Belt", Vector2.ZERO, pv([-19, -3, 26, -2, 25, 8, -17, 8]), PLATE_DARK, RIM.darkened(0.3))
	poly(torso, "Neck", Vector2.ZERO, pv([-6, -44, 14, -44, 12, -66, -2, -66]), HIDE, Color(0, 0, 0, 0), "")
	_arm(torso, "Near", Vector2(24.0, -40.0), HIDE, false)
	var head: EnemyPart = disc(torso, "Head", Vector2(8.0, -69.0), 12.0, HIDE_LIGHT, RIM)
	poly(head, "Horn1", Vector2.ZERO, pv([-8, -8, -11, -17, -1, -10]), BONE, Color.WHITE, "")
	poly(head, "Horn2", Vector2.ZERO, pv([2, -11, 5, -18, 10, -9]), BONE, Color.WHITE, "")
	poly(head, "Jaw", Vector2.ZERO, pv([-1, 2, 15, 0, 17, 10, 1, 12]), HIDE, RIM, "")
	poly(head, "Tusk1", Vector2.ZERO, pv([9, 9, 12, 5, 13, 17]), BONE, Color.WHITE, "")
	poly(head, "Tusk2", Vector2.ZERO, pv([1, 9, 5, 6, 5, 16]), BONE, Color.WHITE, "")
	poly(head, "Brow", Vector2.ZERO, pv([-2, -5, 13, -9, 16, -3, 0, 0]), HIDE_DARK, Color(0, 0, 0, 0), "")
	eye(head, "Eye", Vector2(9.0, -2.0), 3.4)
	var feet: Array[NodePath] = []
	for s: String in ["Back", "Front"]:
		feet.append(root.get_path_to(node(s + "Foot")))
	return finish(feet)


func _arm(torso: EnemyPart, s: String, at: Vector2, col: Color, behind: bool) -> void:
	var upper: EnemyPart = limb(torso, s + "Arm", at, ARM, 19.0, 17.0, col, RIM, "r", behind)
	var pauldron: EnemyPart = disc(upper, s + "Pauldron", Vector2.ZERO, 12.5, PLATE if not behind else PLATE_DARK, RIM, "")
	poly(pauldron, s + "SpikeA", Vector2.ZERO, pv([-8, -7, -6, -19, -1, -10]), BONE, Color.WHITE, "")
	poly(pauldron, s + "SpikeB", Vector2.ZERO, pv([1, -10, 5, -20, 10, -6]), BONE, Color.WHITE, "")
	var fore: EnemyPart = limb(upper, s + "Fore", Vector2(0.0, ARM), ARM, 17.0, 15.0, col, RIM)
	var fist: EnemyPart = disc(fore, s + "Fist", Vector2(0.0, ARM + 5.0), 14.0, col.lightened(0.06), RIM, "")
	for k in 3:
		disc(fist, "%sKnuckle%d" % [s, k], Vector2((k - 1) * 8.0, 10.0), 3.0, BONE.darkened(0.1), Color(0, 0, 0, 0), "")


func pose(clip: StringName, t: float) -> void:
	reset_rest()
	match clip:
		&"idle":
			_idle(t / IDLE_LENGTH)
		&"walk":
			_walk(t / WALK_LENGTH)
		&"attack":
			_attack(t / 0.85)
		&"hurt":
			_hurt(t / 0.26)
		&"death":
			_death(t / 1.1)


func _apply(bob: float, lean: float, head: float, near: Vector2, far: Vector2, feet: Array[Vector2]) -> void:
	shift("Pelvis", Vector2(0.0, bob))
	rot("Torso", lean)
	rot("Head", head)
	rot("NearArm", along(near.x))
	rot("NearFore", near.y - near.x)
	rot("BackArm", along(far.x))
	rot("BackFore", far.y - far.x)
	leg("BackThigh", "BackCalf", "BackFoot", feet[0], Vector2(1.0, -0.1))
	leg("FrontThigh", "FrontCalf", "FrontFoot", feet[1], Vector2(1.0, -0.1))


func _stance() -> Array[Vector2]:
	return [Vector2(root.leg_rest_x[0], -SOLE), Vector2(root.leg_rest_x[1], -SOLE)]


func _idle(u: float) -> void:
	var a: float = u * TAU
	var breathe: float = sin(a)
	_apply(breathe * 1.2, 0.02 + breathe * 0.015, breathe * 0.03, Vector2(1.3 + breathe * 0.03, 1.05), Vector2(1.8 - breathe * 0.03, 1.65), _stance())


func _walk(u: float) -> void:
	var a: float = u * TAU
	var step: float = sin(a)
	var feet: Array[Vector2] = []
	for i in 2:
		var g: Vector2 = gait(i, u)
		feet.append(Vector2(root.leg_rest_x[i] + g.x, -SOLE - g.y))
	var sway: float = step * 0.22
	_apply(-absf(step) * 3.0, 0.05 + 0.03 * sin(a * 2.0), 0.03 * sin(a * 2.0), Vector2(1.3 + sway, 1.05 + sway), Vector2(1.8 - sway, 1.65 - sway), feet)


func _attack(u: float) -> void:
	var a_w: float = smoothstep(0.0, 0.1, u) * (1.0 - smoothstep(0.5, 1.0, u))
	var swing: float = smoothstep(0.06, 0.34, u)
	var slam: float = a_w * swing
	move("Body", Vector2(sin(PI * u) * 8.0, 0.0))
	var near_sw: float = clampf(swing, 0.0, 1.0)
	var far_sw: float = clampf(swing - 0.3, 0.0, 1.0)
	var near := Vector2(lerpf(1.3, lerpf(-2.2, 1.2, near_sw), a_w), lerpf(1.05, lerpf(-1.9, 1.05, near_sw), a_w))
	var far := Vector2(lerpf(1.8, lerpf(-2.4, 1.5, far_sw), a_w), lerpf(1.65, lerpf(-2.0, 1.2, far_sw), a_w))
	_apply(slam * 5.0, 0.02 + a_w * (swing * 0.4 - 0.2), slam * 0.1, near, far, _stance())


func _hurt(u: float) -> void:
	var k: float = 1.0 - u
	_apply(k * 2.0, 0.02 - 0.2 * k, -0.15 * k, Vector2(1.3 - 0.3 * k, 1.05), Vector2(1.8 + 0.3 * k, 1.65), _stance())
	move("Body", Vector2(-4.5 * k, 0.0))
	rot("Body", -0.09 * k)


func _death(u: float) -> void:
	var fall: float = smoothstep(0.0, 1.0, u)
	_apply(2.0 * fall, 0.02 - 0.3 * fall, -0.4 * fall, Vector2(1.3 + 0.9 * fall, 1.05 + 0.6 * fall), Vector2(1.8 + 0.2 * fall, 1.65 + 0.8 * fall), _stance())
	rot("Body", -1.3 * fall)
	move("Body", Vector2(0.0, 4.8 * fall))
