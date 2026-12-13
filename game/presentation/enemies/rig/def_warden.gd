class_name EnemyDefWarden
extends EnemyDef
## Hollow Warden: a towering, crowned and horned armoured husk with a hollow chest that holds a
## glowing void core, a torn cape and a huge jagged greatblade. Enraged: a tall plume of fire and a
## red halo burn behind the whole figure, the eyes, core, horns and blade turn red and extra
## horns grow. The enrage-only parts are drawn only while EnemyRig.enrage > 0.

const ARMOR: Color = Color("2c2440")
const ARMOR_HOT: Color = Color("4a2234")
const ARMOR_LIGHT: Color = Color("42365a")
const ARMOR_FAR: Color = Color("1c1626")
const TRIM: Color = VoidTokens.ENEMY_RIM
const RIM: Color = Color("b6a0ee")
const RIM_HOT: Color = Color("ff7a5a")
const CAPE: Color = Color("432256")
const CAPE_HOT: Color = Color("6a1f38")
const CAPE_DEEP: Color = Color("1f1230")
const BONE: Color = Color("e0d5c2")
const BLADE: Color = Color("756f8f")
const SOLE: float = 9.0
const SH := Vector2(12.0, -56.0)
const FLAMES: int = 11
const RED: Color = VoidTokens.ENEMY_ENRAGED


func id() -> StringName:
	return &"hollow_warden"


func scene_file() -> String:
	return "warden"


func clips() -> Array[Dictionary]:
	return [
		{"name": &"idle", "length": IDLE_LENGTH, "loop": true, "keys": 48},
		{"name": &"walk", "length": WALK_LENGTH, "loop": true, "keys": 100},
		{"name": &"attack", "length": 0.95, "loop": false, "keys": 57},
		{"name": &"hurt", "length": 0.26, "loop": false, "keys": 16},
		{"name": &"death", "length": 1.6, "loop": false, "keys": 64},
		{"name": &"enrage", "length": 0.9, "loop": false, "keys": 54},
	]


func build() -> EnemyRig:
	start(&"hollow_warden", "Warden")
	root.bar_width = 96.0
	root.shadow_radius = Vector2(80.0, 16.0)
	root.cycle_length = 100.0
	root.duty = 0.64
	root.lift = 14.0
	root.leg_phases = PackedFloat32Array([0.0, 0.5])
	root.leg_rest_x = PackedFloat32Array([-12.0, 2.0])
	var body: EnemyPart = joint(root, "Body", Vector2.ZERO, "pr")
	_enrage_fire(body)
	var pelvis: EnemyPart = joint(body, "Pelvis", Vector2(-4.0, -86.0), "pr")
	for s: String in ["Back", "Front"]:
		var col: Color = ARMOR_FAR if s == "Back" else ARMOR
		var hx: float = -8.0 if s == "Back" else 6.0
		var thigh: EnemyPart = limb(pelvis, s + "Thigh", Vector2(hx, 4.0), 44.0, 16.0, 14.0, col, RIM)
		var calf: EnemyPart = limb(thigh, s + "Calf", Vector2(0.0, 44.0), 46.0, 14.0, 12.5, col, RIM)
		poly(calf, s + "Foot", Vector2(0.0, 46.0), pv([-9, -8, 8, -9, 23, 1, 22, 8.5, -10, 8.5]), col.lightened(0.06), RIM)
	var torso: EnemyPart = poly(pelvis, "Torso", Vector2.ZERO, pv([-18, 2, -26, -22, -20, -44, -10, -60, 12, -64, 36, -60, 46, -44, 30, -26, 20, 2]), ARMOR, RIM, "r")
	torso.hot = ARMOR_HOT
	var shoulders: EnemyPart = joint(torso, "Shoulders", SH, "r")
	var cape: EnemyPart = joint(shoulders, "Cape", Vector2.ZERO, "r", true)
	_cape(cape)
	_far_arm(shoulders)
	_chest(torso)
	poly(torso, "Belt", Vector2.ZERO, pv([-17, -3, 19, -3, 21, 11, -15, 12]), ARMOR_LIGHT, RIM, "")
	var buckle: EnemyPart = disc(torso, "Buckle", Vector2(2.0, 4.0), 4.5, Color("b88af0"), Color.WHITE, "")
	buckle.hot = RED
	poly(torso, "ThighPlate", Vector2.ZERO, pv([-16, 10, 20, 10, 14, 34, 0, 28, -12, 36]), ARMOR_LIGHT, RIM, "")
	_pauldron(shoulders, "BackPauldron", Vector2(-30.0, 5.0), ARMOR)
	_near_arm(shoulders)
	_pauldron(shoulders, "FrontPauldron", Vector2(32.0, 3.0), ARMOR_LIGHT)
	_head(shoulders)
	var feet: Array[NodePath] = []
	for s: String in ["Back", "Front"]:
		feet.append(root.get_path_to(node(s + "Foot")))
	return finish(feet)


func _hot(part: EnemyPart, col: Color) -> EnemyPart:
	part.hot = col
	return part


# Everything that only exists while enraged: a wide red halo and a tall plume of fire behind the figure.
func _enrage_fire(body: EnemyPart) -> void:
	var aura: EnemyPart = joint(body, "Aura", Vector2(8.0, -118.0), "s")
	aura.shape = EnemyPart.Shape.GLOW
	aura.radius = 150.0
	aura.color = Color(RED.r, RED.g, RED.b, 0.36)
	aura.enrage_only = true
	aura.tone_exempt = true
	aura.in_silhouette = false
	var core_halo: EnemyPart = joint(aura, "AuraCore", Vector2(0.0, 6.0), "")
	core_halo.shape = EnemyPart.Shape.GLOW
	core_halo.radius = 92.0
	core_halo.color = Color(1.0, 0.42, 0.25, 0.42)
	core_halo.enrage_only = true
	core_halo.tone_exempt = true
	core_halo.in_silhouette = false
	var fire: EnemyPart = joint(body, "Fire", Vector2(0.0, -118.0), "")
	for i in FLAMES:
		var x: float = -92.0 + i * 18.5
		var centre: float = 1.0 - absf(float(i) - float(FLAMES - 1) * 0.5) / (float(FLAMES) * 0.5)
		var f: EnemyPart = joint(fire, "Flame%d" % i, Vector2(x, -4.0 + (i % 2) * 14.0 + (1.0 - centre) * 22.0), "rs")
		f.shape = EnemyPart.Shape.FLAME
		f.length = 120.0 + 70.0 * centre + (i % 3) * 14.0
		f.width = 15.0 + 7.0 * centre
		f.color = Color(1.0, 0.3 + 0.08 * (i % 3), 0.16, 0.86)
		f.rim = Color(1.0, 0.82, 0.46, 0.8)
		f.enrage_only = true
		f.tone_exempt = true
		f.in_silhouette = false


func _cape(cape: EnemyPart) -> void:
	var n: int = 6
	var pts := PackedVector2Array()
	for i in n + 1:
		var u: float = float(i) / float(n)
		pts.append(Vector2(-26.0 + u * 8.0, -4.0 + u * 20.0))
	for i in range(n, -1, -1):
		var u: float = float(i) / float(n)
		var ragged: float = -14.0 if i % 2 == 0 else 6.0
		pts.append(Vector2(-82.0 + u * 40.0, 142.0 + ragged))
	cape.shape = EnemyPart.Shape.POLY
	cape.points = pts
	cape.color = CAPE
	cape.hot = CAPE_HOT
	cape.rim = Color("9a6cd8")
	stroke(cape, "CapeFoldA", pv([-23, 4, -40, 70, -56, 128]), 2.0, CAPE_DEEP)
	stroke(cape, "CapeFoldB", pv([-19, 12, -22, 70, -34, 128]), 2.0, CAPE_DEEP)


func _chest(torso: EnemyPart) -> void:
	var core: Vector2 = Vector2(10.0, -34.0)
	var cavity: EnemyPart = poly(torso, "Cavity", core, pv([-12, -18, 11, -18, 15, 0, 8, 20, -9, 20, -15, 0]), Color("0a070f"), Color("7a56c0"), "")
	cavity.hot = Color("0a070f")
	for i in 4:
		var ry: float = -11.0 + i * 8.0
		stroke(cavity, "Rib%d" % i, pv([-11, ry - 3, 0, ry + 1, 10, ry - 3]), 2.0, BONE.darkened(0.15))
	stroke(cavity, "Spine", pv([0, -17, 0, 19]), 2.4, BONE.darkened(0.3))
	var halo: EnemyPart = joint(cavity, "CoreGlow", Vector2.ZERO, "s")
	halo.shape = EnemyPart.Shape.GLOW
	halo.radius = 22.0
	halo.color = Color(VoidTokens.ENEMY_EYE.r, VoidTokens.ENEMY_EYE.g, VoidTokens.ENEMY_EYE.b, 0.5)
	halo.hot = Color(RED.r, RED.g, RED.b, 0.7)
	halo.tone_exempt = true
	var heart: EnemyPart = disc(cavity, "Core", Vector2.ZERO, 6.5, VoidTokens.ENEMY_EYE, Color(0, 0, 0, 0), "s")
	heart.hot = RED
	heart.outlined = false
	heart.tone_exempt = true
	var spark: EnemyPart = disc(heart, "CoreSpark", Vector2.ZERO, 2.8, Color.WHITE, Color(0, 0, 0, 0), "")
	spark.outlined = false
	spark.tone_exempt = true


func _pauldron(shoulders: EnemyPart, node_name: String, at: Vector2, col: Color) -> void:
	var pts := PackedVector2Array([Vector2(-20, 6), Vector2(-17, -12), Vector2(-2, -20), Vector2(14, -15), Vector2(20, 2), Vector2(9, 12), Vector2(-8, 12)])
	for i in pts.size():
		pts[i] *= 0.85
	var p: EnemyPart = poly(shoulders, node_name, at, pts, col, RIM, "")
	p.hot = ARMOR_HOT
	for k in 3:
		var b: Vector2 = Vector2(-11.0 + k * 10.0, -13.0 - k * 1.5)
		var spike: EnemyPart = poly(p, "%sSpike%d" % [node_name, k], b, pv([-4, 2, 1 + k * 2, -(12 + k * 3), 5, 2]), BONE, Color.WHITE, "")
		spike.hot = Color("ffb09a")
		spike.enrage_grow = 0.35
	var trim: EnemyPart = stroke(p, node_name + "Trim", pv([-14, 2, 0, -7, 15, -1]), 1.6, TRIM)
	trim.hot = RED


func _far_arm(shoulders: EnemyPart) -> void:
	var upper: EnemyPart = limb(shoulders, "BackArm", Vector2(-16.0, 6.0), 42.0, 14.0, 12.5, ARMOR_FAR, RIM, "r", true)
	var fore: EnemyPart = limb(upper, "BackFore", Vector2(0.0, 42.0), 40.0, 12.5, 11.0, ARMOR_FAR, RIM)
	disc(fore, "BackFist", Vector2(0.0, 40.0), 9.0, ARMOR_FAR, RIM, "")


func _near_arm(shoulders: EnemyPart) -> void:
	var upper: EnemyPart = limb(shoulders, "NearArm", Vector2(18.0, 4.0), 42.0, 15.0, 13.5, ARMOR, RIM)
	var fore: EnemyPart = limb(upper, "NearFore", Vector2(0.0, 42.0), 44.0, 13.5, 12.0, ARMOR, RIM)
	var blade: EnemyPart = joint(fore, "Blade", Vector2(0.0, 44.0), "r")
	limb(blade, "Handle", Vector2(0.0, -16.0), 28.0, 6.0, 6.0, ARMOR_FAR, RIM)
	poly(blade, "Guard", Vector2.ZERO, pv([13, 8, -13, 8, -7, 12, 7, 12]), ARMOR_LIGHT, RIM, "")
	var edge: EnemyPart = poly(blade, "Steel", Vector2.ZERO, pv([8, 12, 11, 42, 9, 70, 4, 96, 0, 112, -9, 88, -14, 78, -10, 52, -12, 32, -8, 12]), BLADE, Color("d0cae8"), "")
	edge.hot = Color("8a4a5c")
	edge.rim = Color("d8d0ee")
	var fuller: EnemyPart = stroke(blade, "Fuller", pv([1, 18, 0, 102]), 2.0, Color("2c2840"))
	fuller.hot = Color("7a2030")
	var glow: EnemyPart = stroke(blade, "BladeFire", pv([9, 22, 10, 70, 0, 110]), 3.0, Color(RED.r, RED.g, RED.b, 0.7))
	glow.enrage_only = true
	glow.tone_exempt = true
	glow.in_silhouette = false
	disc(fore, "NearFist", Vector2(0.0, 44.0), 9.5, ARMOR_LIGHT, RIM, "")


func _head(shoulders: EnemyPart) -> void:
	var neck: EnemyPart = poly(shoulders, "Neck", Vector2.ZERO, pv([-6, -2, 8, -2, 6, -22, -6, -20]), ARMOR_FAR, Color(0, 0, 0, 0), "")
	neck.in_silhouette = true
	var head: EnemyPart = joint(shoulders, "Head", Vector2(6.0, -28.0), "pr")
	for s: float in [-1.0, 1.0]:
		var tag: String = "L" if s < 0.0 else "R"
		var base := Vector2(s * 9.0 + 2.0, -8.0)
		var m1: Vector2 = base + Vector2(s * 11.0, -8.0)
		var m2: Vector2 = m1 + Vector2(s * 4.0 + (-3.0 if s < 0.0 else 4.0), -12.0)
		var m3: Vector2 = m2 + Vector2(-s * 7.0 + (-4.0 if s < 0.0 else 3.0), -9.0)
		var typed: Array[Vector2] = [base, m1, m2, m3]
		var widths: Array[float] = [7.0, 5.2, 3.0, 1.2]
		chain(head, "Horn" + tag, typed, widths, BONE, Color.WHITE)
		var extra: EnemyPart = poly(head, "EnrageHorn" + tag, Vector2(s * 12.0 + 2.0, -2.0), pv([0, -4, s * 20.0, 3, 0, 4]), Color("ffb09a"), Color.WHITE, "")
		extra.enrage_only = true
		extra.in_silhouette = false
	var helm: EnemyPart = poly(head, "Helm", Vector2.ZERO, pv([-13, 2, -14, -9, -4, -16, 10, -15, 16, -5, 15, 5, 8, 15, -6, 14]), ARMOR_LIGHT, RIM, "")
	helm.hot = ARMOR_HOT
	poly(head, "Face", Vector2.ZERO, pv([-3, -4, 14, -5, 13, 6, 6, 11, -3, 8]), Color("0a070f"), Color(0, 0, 0, 0), "")
	eye(head, "EyeBack", Vector2(5.0, -0.5), 2.7, 0.4)
	eye(head, "EyeFront", Vector2(11.0, -1.0), 2.5, 0.4)
	stroke(head, "Mouth", pv([0, 8, 4, 10, 8, 9, 12, 10]), 1.6, BONE.darkened(0.2))
	var band: EnemyPart = poly(head, "CrownBand", Vector2.ZERO, pv([-13, -9, 13, -11, 14, -6, -13, -4]), ARMOR_LIGHT, Color("b8a2e6"), "")
	band.hot = ARMOR_HOT
	band.rim = Color("b8a2e6")
	for k in 5:
		var cx: float = -10.0 + k * 5.5
		var up: float = 10.0 + (3.0 if k == 2 else 0.0)
		var spike: EnemyPart = poly(head, "CrownSpike%d" % k, Vector2(cx, -9.0), pv([-2.6, 0, 0.4, -up, 2.8, -0.5]), Color("b8a2e6"), Color.WHITE, "")
		spike.hot = Color("ff8a70")
		spike.enrage_grow = 0.4


func pose(clip: StringName, t: float) -> void:
	reset_rest()
	match clip:
		&"idle":
			_idle(t / IDLE_LENGTH)
		&"walk":
			_walk(t / WALK_LENGTH)
		&"attack":
			_attack(t / 0.95)
		&"hurt":
			_hurt(t / 0.26)
		&"death":
			_death(t / 1.6)
		&"enrage":
			_enrage(t / 0.9)


class Pose:
	var bob: float = 0.0
	var lean: float = 0.05
	var head: float = 0.0
	var head_lift: float = 0.0
	var near: Vector3 = Vector3(1.15, 0.7, -1.2)
	var far: Vector2 = Vector2(1.7, 1.5)
	var cape: float = 0.0
	var feet: Array[Vector2] = []
	var flame: float = 0.0
	var pulse: float = 0.0
	var aura: float = 1.0


func _apply(p: Pose) -> void:
	shift("Pelvis", Vector2(0.0, p.bob))
	rot("Torso", p.lean)
	rot("Head", p.head)
	shift("Head", Vector2(p.head_lift * 3.0, -p.head_lift * 3.0))
	rot("NearArm", along(p.near.x))
	rot("NearFore", p.near.y - p.near.x)
	rot("Blade", p.near.z - p.near.y)
	rot("BackArm", along(p.far.x))
	rot("BackFore", p.far.y - p.far.x)
	rot("Cape", p.cape)
	var core: float = 1.0 + 0.22 * p.pulse
	scl("CoreGlow", Vector2(core, core) * 1.1)
	scl("Core", Vector2(core, core))
	scl("Aura", Vector2.ONE * p.aura * (1.0 + 0.05 * p.pulse))
	for i in FLAMES:
		var f: float = sin(p.flame * 4.0 + i * 1.7)
		var g: float = sin(p.flame * 3.0 + i * 0.9)
		rot("Flame%d" % i, f * 0.1 + (i - FLAMES * 0.5) * 0.018)
		scl("Flame%d" % i, Vector2(1.0 + 0.1 * g, 1.0 + 0.2 * absf(f) + 0.06 * g))
	leg("BackThigh", "BackCalf", "BackFoot", p.feet[0], Vector2(1.0, -0.1))
	leg("FrontThigh", "FrontCalf", "FrontFoot", p.feet[1], Vector2(1.0, -0.1))


func _stance() -> Array[Vector2]:
	return [Vector2(root.leg_rest_x[0], -SOLE), Vector2(root.leg_rest_x[1], -SOLE)]


func _idle(u: float) -> void:
	var a: float = u * TAU
	var p := Pose.new()
	var breath: float = sin(a)
	p.bob = breath * 1.2
	p.lean = 0.05 + breath * 0.012
	p.near = Vector3(1.15 + 0.03 * breath, 0.7 + 0.03 * breath, -1.2)
	p.far = Vector2(1.7 - 0.03 * breath, 1.5)
	p.cape = sin(a) * 0.025
	p.feet = _stance()
	p.flame = a
	p.pulse = sin(a * 2.0)
	_apply(p)


func _walk(u: float) -> void:
	var a: float = u * TAU
	var step: float = sin(a)
	var p := Pose.new()
	for i in 2:
		var g: Vector2 = gait(i, u)
		p.feet.append(Vector2(root.leg_rest_x[i] + g.x, -SOLE - g.y))
	var sway: float = step * 0.12
	p.bob = -absf(step) * 3.5
	p.lean = 0.08 + 0.02 * sin(a * 2.0)
	p.near = Vector3(1.15 + sway * 0.7, 0.7 + sway * 0.7, -1.2)
	p.far = Vector2(1.7 - sway, 1.5 - sway)
	p.cape = -0.07 + step * 0.03
	p.flame = a
	p.pulse = sin(a * 2.0)
	_apply(p)


func _attack(u: float) -> void:
	var a_w: float = smoothstep(0.0, 0.1, u) * (1.0 - smoothstep(0.5, 1.0, u))
	var strike: float = smoothstep(0.06, 0.34, u)
	var slam: float = a_w * strike
	move("Body", Vector2(sin(PI * u) * 14.0, 0.0))
	var p := Pose.new()
	p.feet = _stance()
	p.bob = slam * 5.0
	p.lean = 0.05 + a_w * (strike * 0.5 - 0.22)
	p.near = Vector3(lerpf(1.15, lerpf(-2.5, 0.75, strike), a_w), lerpf(0.7, lerpf(-2.0, 0.6, strike), a_w), lerpf(-1.2, lerpf(-2.55, 1.15, strike), a_w))
	p.far = Vector2(1.7 - a_w * 0.2, 1.5)
	p.head = slam * 0.1
	p.cape = -0.05 * a_w
	p.flame = u * TAU * 1.0
	_apply(p)


func _hurt(u: float) -> void:
	var k: float = 1.0 - u
	var p := Pose.new()
	p.feet = _stance()
	p.bob = k * 2.0
	p.lean = 0.05 - 0.16 * k
	p.head = -0.12 * k
	p.near = Vector3(1.15 - 0.25 * k, 0.7, -1.2 + 0.2 * k)
	_apply(p)
	move("Body", Vector2(-4.0 * k, 0.0))
	rot("Body", -0.06 * k)


func _death(u: float) -> void:
	var fall: float = smoothstep(0.0, 1.0, u)
	var p := Pose.new()
	p.feet = _stance()
	p.bob = 3.0 * fall
	p.lean = 0.05 - 0.3 * fall
	p.head = -0.4 * fall
	p.near = Vector3(1.15 + 0.8 * fall, 0.7 + 0.6 * fall, -1.2 + 0.9 * fall)
	p.far = Vector2(1.7 + 0.3 * fall, 1.5 + 0.5 * fall)
	p.cape = 0.1 * fall
	p.aura = 1.0 - fall
	_apply(p)
	rot("Body", -1.1 * fall)
	move("Body", Vector2(0.0, 8.0 * fall))


func _enrage(u: float) -> void:
	# Roar: rear back, blade and arm thrown skyward, flames surge.
	var roar: float = sin(clampf(u, 0.0, 1.0) * PI)
	var p := Pose.new()
	p.feet = _stance()
	p.bob = -roar * 3.0
	p.lean = 0.05 - 0.2 * roar
	p.head = -0.22 * roar
	p.head_lift = roar
	p.near = Vector3(lerpf(1.15, -1.6, roar), lerpf(0.7, -1.2, roar), lerpf(-1.2, -1.65, roar))
	p.far = Vector2(1.7 - roar * 1.6, 1.5 - roar * 1.2)
	p.cape = -0.1 * roar
	p.flame = u * TAU * 3.0
	p.pulse = roar * 2.0
	p.aura = 1.0 + 0.5 * roar
	_apply(p)
