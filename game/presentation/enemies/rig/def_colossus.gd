class_name EnemyDefColossus
extends EnemyDef
## Quarry Colossus (A03 boss): a heap of cut pale stone on two pillar legs, a small head sunk
## between boulder shoulders, bone scaffolding lashed to its back and two fists bigger than its
## hips. Both fists go overhead to wind up the slam.

const STONE: Color = Color("8f8676")
const STONE_LIGHT: Color = Color("b0a691")
const STONE_FAR: Color = Color("57514a")
const STONE_DARK: Color = Color("3b3732")
const BONE: Color = Color("e4dac0")
const CORE: Color = Color("ffb648")
const RIM: Color = Color("f2e8cc")
const SOLE: float = 12.0
const THIGH: float = 34.0
const ARM: float = 52.0


func id() -> StringName:
	return &"quarry_colossus"


func scene_file() -> String:
	return "colossus"


func clips() -> Array[Dictionary]:
	return [
		{"name": &"idle", "length": IDLE_LENGTH, "loop": true, "keys": 48},
		{"name": &"walk", "length": WALK_LENGTH, "loop": true, "keys": 100},
		{"name": &"windup", "length": 1.0, "loop": false, "keys": 60},
		{"name": &"attack", "length": 0.7, "loop": false, "keys": 42},
		{"name": &"hurt", "length": 0.26, "loop": false, "keys": 16},
		{"name": &"death", "length": 1.8, "loop": false, "keys": 72},
	]


func build() -> EnemyRig:
	start(&"quarry_colossus", "Colossus")
	root.bar_width = 120.0
	root.shadow_radius = Vector2(96.0, 20.0)
	root.cycle_length = 72.0
	root.duty = 0.7
	root.lift = 12.0
	root.leg_phases = PackedFloat32Array([0.0, 0.5])
	root.leg_rest_x = PackedFloat32Array([-26.0, 22.0])
	var body: EnemyPart = joint(root, "Body", Vector2.ZERO, "pr")
	var pelvis: EnemyPart = joint(body, "Pelvis", Vector2(0.0, -74.0), "pr")
	for s: String in ["Back", "Front"]:
		var col: Color = STONE_FAR if s == "Back" else STONE
		var hx: float = -22.0 if s == "Back" else 20.0
		var thigh: EnemyPart = limb(pelvis, s + "Thigh", Vector2(hx, 0.0), THIGH, 30.0, 27.0, col, RIM)
		var calf: EnemyPart = limb(thigh, s + "Calf", Vector2(0.0, THIGH), THIGH, 32.0, 36.0, col, RIM)
		poly(calf, s + "Foot", Vector2(0.0, THIGH), pv([-20, -10, 16, -12, 28, 0, 27, SOLE, -22, SOLE]), col.darkened(0.15), RIM)
	poly(pelvis, "Hips", Vector2.ZERO, pv([-34, -10, 32, -12, 26, 12, -28, 14]), STONE_DARK, RIM, "")
	var torso: EnemyPart = poly(pelvis, "Torso", Vector2.ZERO, pv([
		-30, -6, -52, -40, -54, -82, -34, -104, 8, -112, 46, -96, 54, -60, 30, -8]), STONE, RIM)
	_scaffold(torso)
	_arm(torso, "Back", Vector2(-34.0, -74.0), STONE_FAR, true)
	poly(torso, "ChestBlock", Vector2.ZERO, pv([-24, -30, -36, -66, -6, -80, 34, -72, 38, -44, 14, -24]), STONE_LIGHT, RIM, "")
	stroke(torso, "CrackA", pv([-4, -78, 2, -62, -8, -50, 4, -38, 0, -26]), 3.4, CORE.darkened(0.15))
	stroke(torso, "CrackB", pv([2, -62, 18, -56, 24, -44]), 2.6, CORE.darkened(0.15))
	var heart: EnemyPart = joint(torso, "CoreGlow", Vector2(-2.0, -54.0), "s")
	heart.shape = EnemyPart.Shape.GLOW
	heart.radius = 28.0
	heart.color = Color(CORE.r, CORE.g, CORE.b, 0.55)
	heart.tone_exempt = true
	heart.in_silhouette = false
	var head: EnemyPart = poly(torso, "Head", Vector2(30.0, -96.0), pv([-16, 6, -18, -16, -4, -26, 18, -22, 24, -6, 18, 10]), STONE_LIGHT, RIM, "pr")
	poly(head, "Brow", Vector2.ZERO, pv([-8, -16, 24, -15, 23, -7, -6, -8]), STONE_DARK, Color(0, 0, 0, 0), "")
	poly(head, "Jaw", Vector2.ZERO, pv([-4, 2, 22, 0, 20, 14, 2, 14]), STONE, RIM, "")
	eye(head, "Eye", Vector2(12.0, -5.0), 4.0)
	eye(head, "EyeB", Vector2(1.0, -5.0), 2.8)
	poly(torso, "ShoulderRock", Vector2(-30.0, -96.0), pv([-32, 14, -28, -16, -4, -30, 24, -18, 26, 10, -2, 22]), STONE, RIM, "")
	poly(torso, "ShoulderShard", Vector2(-46.0, -112.0), pv([-8, 10, -12, -20, 4, -8, 10, 8]), STONE_LIGHT, RIM, "")
	_arm(torso, "Near", Vector2(38.0, -76.0), STONE, false)
	var feet: Array[NodePath] = []
	for s: String in ["Back", "Front"]:
		feet.append(root.get_path_to(node(s + "Foot")))
	return finish(feet)


func _scaffold(torso: EnemyPart) -> void:
	var frame: EnemyPart = joint(torso, "Scaffold", Vector2.ZERO, "", true)
	for pair: Array in [[-50, -60, -76, -140], [-30, -90, -46, -152], [-70, -112, -30, -124], [-68, -132, -36, -144]]:
		var a := Vector2(pair[0], pair[1])
		var b := Vector2(pair[2], pair[3])
		var d: Vector2 = b - a
		var beam: EnemyPart = limb(frame, "Beam%d" % frame.get_child_count(), a, d.length(), 6.0, 5.0, BONE.darkened(0.2), RIM, "")
		beam.rotation = atan2(-d.x, d.y)


func _arm(torso: EnemyPart, s: String, at: Vector2, col: Color, behind: bool) -> void:
	var upper: EnemyPart = limb(torso, s + "Arm", at, ARM, 28.0, 24.0, col, RIM, "r", behind)
	var fore: EnemyPart = limb(upper, s + "Fore", Vector2(0.0, ARM), ARM - 8.0, 28.0, 38.0, col, RIM)
	var fist: EnemyPart = poly(fore, s + "Fist", Vector2(0.0, ARM - 2.0), pv([-24, -16, 20, -18, 28, 6, 14, 22, -18, 22, -28, 4]), col.lightened(0.08), RIM, "")
	for k in 3:
		stroke(fist, "%sSeam%d" % [s, k], pv([-12 + k * 12, 6, -11 + k * 12, 21]), 2.6, STONE_DARK)


func pose(clip: StringName, t: float) -> void:
	reset_rest()
	scl("CoreGlow", Vector2.ONE)
	match clip:
		&"idle":
			_idle(t / IDLE_LENGTH)
		&"walk":
			_walk(t / WALK_LENGTH)
		&"windup":
			_strike(smoothstep(0.0, 1.0, t), 0.0)
		&"attack":
			var u: float = t / 0.7
			_strike(1.0, smoothstep(0.12, 0.3, u))
		&"hurt":
			_hurt(t / 0.26)
		&"death":
			_death(t / 1.8)


func _apply(bob: float, lean: float, head: float, near: Vector2, far: Vector2, core: float, feet: Array[Vector2]) -> void:
	shift("Pelvis", Vector2(0.0, bob))
	rot("Torso", lean)
	rot("Head", head)
	shift("Head", Vector2.ZERO)
	rot("NearArm", along(near.x))
	rot("NearFore", near.y - near.x)
	rot("BackArm", along(far.x))
	rot("BackFore", far.y - far.x)
	scl("CoreGlow", Vector2.ONE * core)
	leg("BackThigh", "BackCalf", "BackFoot", feet[0], Vector2(1.0, -0.1))
	leg("FrontThigh", "FrontCalf", "FrontFoot", feet[1], Vector2(1.0, -0.1))


func _stance() -> Array[Vector2]:
	return [Vector2(root.leg_rest_x[0], -SOLE), Vector2(root.leg_rest_x[1], -SOLE)]


func _idle(u: float) -> void:
	var a: float = u * TAU
	var b: float = sin(a)
	_apply(b * 1.2, 0.08 + 0.012 * b, 0.02 * b, Vector2(1.25 + 0.02 * b, 1.35), Vector2(1.9 - 0.02 * b, 1.7), 1.0 + 0.12 * sin(a * 2.0), _stance())


func _walk(u: float) -> void:
	var a: float = u * TAU
	var step: float = sin(a)
	var feet: Array[Vector2] = []
	for i in 2:
		var g: Vector2 = gait(i, u)
		feet.append(Vector2(root.leg_rest_x[i] + g.x, -SOLE - g.y))
	_apply(-absf(step) * 4.0, 0.12 + 0.02 * sin(a * 2.0), 0.03 * sin(a * 2.0), Vector2(1.25 + 0.22 * step, 1.35 + 0.22 * step), Vector2(1.9 - 0.22 * step, 1.7 - 0.22 * step), 1.0, feet)


## coil hoists both fists overhead; strike brings them down in front of its feet.
func _strike(coil: float, strike: float) -> void:
	var rear: float = coil * (1.0 - strike)
	var near := Vector2(lerpf(1.25, lerpf(-1.75, 0.85, strike), coil), lerpf(1.35, lerpf(-1.3, 1.45, strike), coil))
	var far := Vector2(lerpf(1.9, lerpf(-1.95, 1.0, strike), coil), lerpf(1.7, lerpf(-1.55, 1.55, strike), coil))
	_apply(14.0 * strike - 5.0 * rear, 0.08 - 0.26 * rear + 0.42 * strike, -0.12 * rear + 0.1 * strike, near, far, 1.0 + 1.2 * rear, _stance())
	move("Body", Vector2(-6.0 * rear + 12.0 * strike, 0.0))


func _hurt(u: float) -> void:
	var k: float = 1.0 - u
	_apply(k * 3.0, 0.08 - 0.1 * k, -0.12 * k, Vector2(1.25 - 0.2 * k, 1.35), Vector2(1.9 + 0.2 * k, 1.7), 1.0 + 0.4 * k, _stance())
	move("Body", Vector2(-3.0 * k, 0.0))


func _death(u: float) -> void:
	var fall: float = smoothstep(0.0, 1.0, u)
	_apply(34.0 * fall, 0.08 + 0.55 * fall, 0.4 * fall, Vector2(1.25 + 0.25 * fall, 1.35 + 0.2 * fall), Vector2(1.9 - 0.2 * fall, 1.7), 1.0 - 0.9 * fall, _stance())
	rot("Body", 0.12 * fall)
	shift("Head", Vector2(6.0 * fall, 24.0 * fall))
