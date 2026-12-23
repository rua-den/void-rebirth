class_name EnemyDefMatron
extends EnemyDef
## Mire Matron (A02 boss): a broad, low brood mother. A sagging moss-green mound with glowing egg
## sacs, a reed crown, stubby legs and a wide toothed maw slung at the front.

const SKIN: Color = Color("3d5f4c")
const SKIN_FAR: Color = Color("24392f")
const BELLY: Color = Color("7d9a62")
const HUMP: Color = Color("2f4d40")
const SAC: Color = Color("b4d552")
const SAC_DARK: Color = Color("6f8e2e")
const BILE: Color = Color("dcff66")
const REED: Color = Color("8a7a4a")
const BONE: Color = Color("e6dfc4")
const RIM: Color = Color("bfe8b4")
const SOLE: float = 8.0
const SACS: Array[Vector3] = [Vector3(-48, -28, 14), Vector3(-26, -46, 17), Vector3(3, -53, 13), Vector3(-55, -5, 10), Vector3(22, -45, 9)]


func id() -> StringName:
	return &"mire_matron"


func scene_file() -> String:
	return "matron"


func clips() -> Array[Dictionary]:
	return [
		{"name": &"idle", "length": IDLE_LENGTH, "loop": true, "keys": 48},
		{"name": &"walk", "length": WALK_LENGTH, "loop": true, "keys": 100},
		{"name": &"windup", "length": 0.75, "loop": false, "keys": 45},
		{"name": &"attack", "length": 0.6, "loop": false, "keys": 36},
		{"name": &"hurt", "length": 0.26, "loop": false, "keys": 16},
		{"name": &"death", "length": 1.6, "loop": false, "keys": 64},
	]


func build() -> EnemyRig:
	start(&"mire_matron", "Matron")
	root.bar_width = 104.0
	root.shadow_radius = Vector2(88.0, 18.0)
	root.cycle_length = 46.0
	root.duty = 0.7
	root.lift = 8.0
	root.leg_phases = PackedFloat32Array([0.0, 0.5])
	root.leg_rest_x = PackedFloat32Array([-34.0, 26.0])
	var body: EnemyPart = joint(root, "Body", Vector2.ZERO, "pr")
	# Static splayed side legs widen the low silhouette.
	for x: float in [-58.0, 46.0]:
		var side: float = signf(x)
		var stub: EnemyPart = limb(body, "Stub%d" % int(side + 1.0), Vector2(x, -30.0), 26.0, 17.0, 11.0, SKIN_FAR, RIM, "", true)
		stub.rotation = -side * 0.75
	var pelvis: EnemyPart = joint(body, "Pelvis", Vector2(0.0, -36.0), "pr")
	for s: String in ["Back", "Front"]:
		var col: Color = SKIN_FAR if s == "Back" else SKIN
		var hx: float = -30.0 if s == "Back" else 24.0
		var thigh: EnemyPart = limb(pelvis, s + "Thigh", Vector2(hx, 2.0), 19.0, 22.0, 16.0, col, RIM)
		var calf: EnemyPart = limb(thigh, s + "Calf", Vector2(0.0, 19.0), 18.0, 16.0, 12.0, col, RIM)
		poly(calf, s + "Foot", Vector2(0.0, 18.0), pv([-12, -4, 4, -6, 14, -2, 22, 3, 16, SOLE, -13, SOLE]), col.darkened(0.2), RIM)
	var torso: EnemyPart = poly(pelvis, "Torso", Vector2.ZERO, pv([
		-68, 10, -72, -12, -60, -34, -38, -48, -8, -54, 24, -46, 46, -30, 54, -10, 46, 8, 18, 18, -28, 20]), SKIN, RIM, "rs")
	poly(torso, "Hump", Vector2.ZERO, pv([-66, -8, -56, -30, -36, -44, -8, -50, 20, -43, 34, -32, 2, -26, -34, -20]), HUMP, Color(0, 0, 0, 0), "")
	poly(torso, "Belly", Vector2.ZERO, pv([-46, 8, -20, -2, 16, -4, 42, 2, 18, 16, -26, 18]), BELLY, Color(0, 0, 0, 0), "")
	for i in 3:
		stroke(torso, "Fold%d" % i, pv([-34 + i * 26, 2, -28 + i * 26, 14]), 2.0, SKIN_FAR)
	for i in SACS.size():
		var spec: Vector3 = SACS[i]
		var sac: EnemyPart = disc(torso, "Sac%d" % i, Vector2(spec.x, spec.y), spec.z, SAC, BILE, "s")
		disc(sac, "Sac%dShine" % i, Vector2(-spec.z * 0.32, -spec.z * 0.32), spec.z * 0.3, BILE, Color(0, 0, 0, 0), "").outlined = false
		disc(sac, "Sac%dEmbryo" % i, Vector2(spec.z * 0.15, spec.z * 0.2), spec.z * 0.36, SAC_DARK, Color(0, 0, 0, 0), "").outlined = false
	var head: EnemyPart = joint(torso, "Head", Vector2(42.0, -26.0), "pr")
	poly(head, "Skull", Vector2.ZERO, pv([-12, -12, 4, -24, 24, -20, 38, -8, 34, 2, -6, 6]), SKIN, RIM, "")
	for k in 5:
		var reed: EnemyPart = poly(head, "Reed%d" % k, Vector2(-8.0 + k * 7.5, -18.0 - sin(k * 0.8) * 4.0),
			pv([-2, 2, -6 + k * 3, -18 - (k % 2) * 9, 2, 1]), REED, BONE, "")
		reed.in_silhouette = true
	eye(head, "Eye", Vector2(17.0, -12.0), 4.2)
	eye(head, "EyeB", Vector2(29.0, -9.0), 2.8)
	var jaw: EnemyPart = joint(head, "Jaw", Vector2(0.0, 2.0), "r")
	poly(jaw, "JawBone", Vector2.ZERO, pv([-6, 0, 36, -2, 38, 8, 22, 18, 0, 14]), SKIN_FAR, RIM, "")
	for k in 4:
		poly(jaw, "Tooth%d" % k, Vector2(9.0 + k * 8.0, 0.0), pv([-3, 1, 0, -8, 3, 1]), BONE, Color.WHITE, "")
		poly(head, "Fang%d" % k, Vector2(10.0 + k * 8.0, 2.0), pv([-3, 0, 0, 8, 3, 0]), BONE, Color.WHITE, "")
	var glow: EnemyPart = joint(head, "MawGlow", Vector2(26.0, 6.0), "s")
	glow.shape = EnemyPart.Shape.GLOW
	glow.radius = 30.0
	glow.color = Color(BILE.r, BILE.g, BILE.b, 0.8)
	glow.tone_exempt = true
	glow.in_silhouette = false
	var feet: Array[NodePath] = []
	for s: String in ["Back", "Front"]:
		feet.append(root.get_path_to(node(s + "Foot")))
	return finish(feet)


func pose(clip: StringName, t: float) -> void:
	reset_rest()
	scl("MawGlow", Vector2.ONE * 0.05)
	match clip:
		&"idle":
			_idle(t / IDLE_LENGTH)
		&"walk":
			_walk(t / WALK_LENGTH)
		&"windup":
			_strike(smoothstep(0.0, 1.0, t / 0.75), 0.0)
		&"attack":
			var u: float = t / 0.6
			_strike(1.0, smoothstep(0.12, 0.36, u))
		&"hurt":
			_hurt(t / 0.26)
		&"death":
			_death(t / 1.6)


func _apply(bob: float, swell: Vector2, head_at: Vector2, head: float, jaw: float, sac: float, phase: float, feet: Array[Vector2]) -> void:
	shift("Pelvis", Vector2(0.0, bob))
	scl("Torso", swell)
	shift("Head", head_at)
	rot("Head", head)
	rot("Jaw", jaw)
	for i in SACS.size():
		scl("Sac%d" % i, Vector2.ONE * (sac + 0.07 * sin(phase + i * 1.9)))
	leg("BackThigh", "BackCalf", "BackFoot", feet[0], Vector2(1.0, -0.4))
	leg("FrontThigh", "FrontCalf", "FrontFoot", feet[1], Vector2(1.0, -0.4))


func _stance() -> Array[Vector2]:
	return [Vector2(root.leg_rest_x[0], -SOLE), Vector2(root.leg_rest_x[1], -SOLE)]


func _idle(u: float) -> void:
	var a: float = u * TAU
	_apply(sin(a) * 1.5, Vector2(1.0 - 0.015 * sin(a), 1.0 + 0.025 * sin(a)), Vector2.ZERO, 0.03 * sin(a), 0.12 + 0.06 * sin(a * 2.0), 1.0, a * 2.0, _stance())


func _walk(u: float) -> void:
	var a: float = u * TAU
	var feet: Array[Vector2] = []
	for i in 2:
		var g: Vector2 = gait(i, u)
		feet.append(Vector2(root.leg_rest_x[i] + g.x, -SOLE - g.y))
	_apply(-absf(sin(a)) * 4.0, Vector2(1.0 + 0.03 * sin(a * 2.0), 1.0 - 0.04 * sin(a * 2.0)), Vector2.ZERO, 0.05 * sin(a * 2.0), 0.14, 1.0, a * 2.0, feet)
	rot("Body", 0.035 * sin(a))


## coil swells the body and sacs and rears the head; strike lunges the maw and empties them.
func _strike(coil: float, strike: float) -> void:
	var rear: float = coil * (1.0 - strike)
	_apply(3.0 * strike - 4.0 * rear, Vector2(1.0 - 0.04 * rear + 0.08 * strike, 1.0 + 0.16 * rear - 0.1 * strike),
		Vector2(-9.0 * rear + 13.0 * strike, -13.0 * rear + 8.0 * strike), -0.42 * rear + 0.2 * strike,
		0.12 + 0.3 * coil + 0.35 * strike, 1.0 + 0.3 * rear - 0.2 * strike, 0.0, _stance())
	scl("MawGlow", Vector2.ONE * maxf(0.05, coil * (1.0 - strike * 0.7)))


func _hurt(u: float) -> void:
	var k: float = 1.0 - u
	_apply(k * 3.0, Vector2(1.0 + 0.04 * k, 1.0 - 0.07 * k), Vector2(-5.0 * k, -3.0 * k), -0.14 * k, 0.12 + 0.3 * k, 1.0 - 0.08 * k, 0.0, _stance())
	move("Body", Vector2(-4.0 * k, 0.0))


func _death(u: float) -> void:
	var fall: float = smoothstep(0.0, 1.0, u)
	_apply(16.0 * fall, Vector2(1.0 + 0.18 * fall, 1.0 - 0.45 * fall), Vector2(4.0 * fall, 20.0 * fall), 0.3 * fall, 0.12 + 0.5 * fall, 1.0 - 0.6 * fall, 0.0, _stance())
