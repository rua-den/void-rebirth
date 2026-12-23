class_name EnemyDefSpitter
extends EnemyDef
## Spitter (A02): a hunched marsh lobber on bent bird legs, a bloated bile gland riding high on
## its back and a long craned neck ending in a funnel mouth. Ranged: the mouth glows while it winds up.

const SKIN: Color = Color("3f6f62")
const SKIN_FAR: Color = Color("24443d")
const BELLY: Color = Color("5f8f6a")
const SAC: Color = Color("a9c84a")
const SAC_DARK: Color = Color("6c8a2c")
const RIM: Color = Color("bdf0c8")
const BILE: Color = Color("d8ff5a")
const SOLE: float = 4.0


func id() -> StringName:
	return &"spitter"


func clips() -> Array[Dictionary]:
	return [
		{"name": &"idle", "length": IDLE_LENGTH, "loop": true, "keys": 48},
		{"name": &"walk", "length": WALK_LENGTH, "loop": true, "keys": 100},
		{"name": &"windup", "length": 0.5, "loop": false, "keys": 30},
		{"name": &"attack", "length": 0.42, "loop": false, "keys": 26},
		{"name": &"hurt", "length": 0.26, "loop": false, "keys": 16},
		{"name": &"death", "length": 0.8, "loop": false, "keys": 40},
	]


func build() -> EnemyRig:
	start(&"spitter", "Spitter")
	root.bar_width = 34.0
	root.shadow_radius = Vector2(24.0, 6.0)
	root.cycle_length = 28.0
	root.duty = 0.6
	root.lift = 6.0
	root.leg_phases = PackedFloat32Array([0.0, 0.5])
	root.leg_rest_x = PackedFloat32Array([-6.0, 6.0])
	var body: EnemyPart = joint(root, "Body", Vector2.ZERO, "pr")
	var pelvis: EnemyPart = joint(body, "Pelvis", Vector2(-4.0, -24.0), "pr")
	for s: String in ["Back", "Front"]:
		var col: Color = SKIN_FAR if s == "Back" else SKIN
		var thigh: EnemyPart = limb(pelvis, s + "Thigh", Vector2(0.0, 0.0), 15.0, 9.0, 6.0, col, RIM)
		var calf: EnemyPart = limb(thigh, s + "Calf", Vector2(0.0, 15.0), 16.0, 6.0, 4.0, col, RIM)
		poly(calf, s + "Foot", Vector2(0.0, 16.0), pv([-6, -1, 0, -4, 12, 1, 11, SOLE, -5, SOLE]), col.darkened(0.2), RIM)
	var torso: EnemyPart = poly(pelvis, "Torso", Vector2.ZERO, pv([-10, 4, -16, -8, -10, -20, 6, -22, 18, -14, 16, -2, 4, 6]), SKIN, RIM)
	var gland: EnemyPart = disc(torso, "Gland", Vector2(-13.0, -20.0), 15.0, SAC, BILE, "s")
	disc(gland, "GlandSpotA", Vector2(-5.0, -5.0), 4.0, BILE, Color(0, 0, 0, 0), "")
	disc(gland, "GlandSpotB", Vector2(4.0, 3.0), 2.8, SAC_DARK, Color(0, 0, 0, 0), "")
	disc(gland, "GlandSpotC", Vector2(-3.0, 7.0), 2.2, SAC_DARK, Color(0, 0, 0, 0), "")
	for k in 3:
		poly(gland, "Quill%d" % k, Vector2(-9.0 + k * 7.0, -12.0 + absf(k - 1) * 2.0), pv([-3, 1, -5 + k, -11, 3, 0]), SKIN_FAR, RIM, "")
	poly(torso, "Belly", Vector2.ZERO, pv([-4, 3, 2, -8, 15, -10, 14, -2, 4, 5]), BELLY, Color(0, 0, 0, 0), "")
	var neck: EnemyPart = joint(torso, "Neck", Vector2(10.0, -16.0), "r")
	limb(neck, "NeckSeg", Vector2.ZERO, 17.0, 10.0, 8.0, SKIN, RIM, "").rotation = -2.35
	var head: EnemyPart = disc(neck, "Head", Vector2(12.0, -12.0), 8.5, SKIN, RIM)
	poly(head, "Snout", Vector2.ZERO, pv([3, -6, 15, -5, 22, -9, 23, 9, 15, 5, 2, 7]), SKIN, RIM, "")
	poly(head, "Mouth", Vector2.ZERO, pv([21, -6, 23, -7, 23, 7, 21, 6]), BILE, Color(0, 0, 0, 0), "")
	poly(head, "Frill", Vector2.ZERO, pv([-4, -6, -13, -14, -9, -3, -14, 3, -3, 3]), SAC_DARK, RIM, "")
	eye(head, "Eye", Vector2(3.0, -3.0), 3.0)
	var drool: EnemyPart = joint(head, "MouthGlow", Vector2(25.0, 0.0), "s")
	drool.shape = EnemyPart.Shape.GLOW
	drool.radius = 16.0
	drool.color = Color(BILE.r, BILE.g, BILE.b, 0.85)
	drool.tone_exempt = true
	drool.in_silhouette = false
	var arm: EnemyPart = limb(torso, "FrontArm", Vector2(10.0, -6.0), 9.0, 5.0, 4.0, SKIN, RIM)
	limb(arm, "FrontFore", Vector2(0.0, 9.0), 9.0, 4.0, 3.0, SKIN, RIM)
	var feet: Array[NodePath] = []
	for s: String in ["Back", "Front"]:
		feet.append(root.get_path_to(node(s + "Foot")))
	return finish(feet)


func pose(clip: StringName, t: float) -> void:
	reset_rest()
	scl("MouthGlow", Vector2.ONE * 0.05)
	match clip:
		&"idle":
			_idle(t / IDLE_LENGTH)
		&"walk":
			_walk(t / WALK_LENGTH)
		&"windup":
			_strike(smoothstep(0.0, 1.0, t / 0.5), 0.0)
		&"attack":
			var u: float = t / 0.42
			_strike(1.0, smoothstep(0.12, 0.34, u))
		&"hurt":
			_hurt(t / 0.26)
		&"death":
			_death(t / 0.8)


func _apply(bob: float, lean: float, neck: float, head: float, gland: float, arm: float, feet: Array[Vector2]) -> void:
	shift("Pelvis", Vector2(0.0, bob))
	rot("Torso", lean)
	rot("Neck", neck)
	rot("Head", head)
	scl("Gland", Vector2.ONE * gland)
	rot("FrontArm", along(arm))
	rot("FrontFore", -0.5)
	leg("BackThigh", "BackCalf", "BackFoot", feet[0], Vector2(1.0, 0.25))
	leg("FrontThigh", "FrontCalf", "FrontFoot", feet[1], Vector2(1.0, 0.25))


func _stance() -> Array[Vector2]:
	return [Vector2(root.leg_rest_x[0], -SOLE), Vector2(root.leg_rest_x[1], -SOLE)]


func _idle(u: float) -> void:
	var a: float = u * TAU
	_apply(sin(a * 2.0) * 0.9, 0.0, 0.05 * sin(a), -0.04 * sin(a), 1.0 + 0.04 * sin(a * 2.0), 1.3, _stance())


func _walk(u: float) -> void:
	var a: float = u * TAU
	var feet: Array[Vector2] = []
	for i in 2:
		var g: Vector2 = gait(i, u)
		feet.append(Vector2(root.leg_rest_x[i] + g.x, -SOLE - g.y))
	_apply(-absf(sin(a)) * 2.4, 0.06, 0.1 * sin(a * 2.0), -0.08 * sin(a * 2.0), 1.0 + 0.05 * sin(a * 2.0), 1.3 + 0.3 * sin(a), feet)


## coil rears the neck back and swells the gland; strike whips the head forward and empties it.
func _strike(coil: float, strike: float) -> void:
	var rear: float = coil * (1.0 - strike)
	_apply(coil * 2.0 - strike * 1.5, -0.3 * rear + 0.22 * strike, -0.7 * rear + 0.55 * strike,
		0.25 * rear - 0.3 * strike, 1.0 + 0.32 * rear - 0.18 * strike, 1.3 - 0.6 * rear, _stance())
	move("Body", Vector2(-3.0 * rear + 5.0 * strike, 0.0))
	scl("MouthGlow", Vector2.ONE * maxf(0.05, coil * (1.0 - strike * 0.8)))


func _hurt(u: float) -> void:
	var k: float = 1.0 - u
	_apply(k * 2.0, -0.2 * k, -0.4 * k, -0.2 * k, 1.0 - 0.08 * k, 1.3 - 0.4 * k, _stance())
	move("Body", Vector2(-4.0 * k, 0.0))


func _death(u: float) -> void:
	var fall: float = smoothstep(0.0, 1.0, u)
	_apply(9.0 * fall, 0.35 * fall, 1.0 * fall, 0.4 * fall, 1.0 - 0.55 * fall, 1.3 + 0.5 * fall, _stance())
	rot("Body", 0.25 * fall)
	move("Body", Vector2(2.0 * fall, 4.0 * fall))
