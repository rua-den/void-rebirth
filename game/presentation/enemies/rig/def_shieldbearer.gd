class_name EnemyDefShieldbearer
extends EnemyDef
## Shieldbearer (A03): a stocky quarry guard behind a tall slab shield carried in front, a
## horned bucket helm and a short maul at the back. The shield is the silhouette: it covers the
## body from the facing side.

const PLATE: Color = Color("4f5f7c")
const PLATE_FAR: Color = Color("2e394e")
const CLOTH: Color = Color("2b2436")
const STEEL: Color = Color("8fa3c4")
const STEEL_DARK: Color = Color("56688a")
const RIM: Color = Color("cfe4ff")
const BRONZE: Color = Color("c99a52")
const SOLE: float = 5.0


func id() -> StringName:
	return &"shieldbearer"


func clips() -> Array[Dictionary]:
	return [
		{"name": &"idle", "length": IDLE_LENGTH, "loop": true, "keys": 48},
		{"name": &"walk", "length": WALK_LENGTH, "loop": true, "keys": 100},
		{"name": &"windup", "length": 0.34, "loop": false, "keys": 20},
		{"name": &"attack", "length": 0.46, "loop": false, "keys": 28},
		{"name": &"hurt", "length": 0.26, "loop": false, "keys": 16},
		{"name": &"death", "length": 0.95, "loop": false, "keys": 48},
	]


func build() -> EnemyRig:
	start(&"shieldbearer", "Shieldbearer")
	root.bar_width = 48.0
	root.shadow_radius = Vector2(34.0, 8.0)
	root.cycle_length = 32.0
	root.duty = 0.66
	root.lift = 5.0
	root.leg_phases = PackedFloat32Array([0.0, 0.5])
	root.leg_rest_x = PackedFloat32Array([-10.0, 3.0])
	var body: EnemyPart = joint(root, "Body", Vector2.ZERO, "pr")
	var pelvis: EnemyPart = joint(body, "Pelvis", Vector2(-4.0, -36.0), "pr")
	for s: String in ["Back", "Front"]:
		var col: Color = PLATE_FAR if s == "Back" else PLATE
		var thigh: EnemyPart = limb(pelvis, s + "Thigh", Vector2.ZERO, 18.0, 13.0, 11.0, col, RIM)
		var calf: EnemyPart = limb(thigh, s + "Calf", Vector2(0.0, 18.0), 19.0, 11.0, 9.0, col, RIM)
		poly(calf, s + "Foot", Vector2(0.0, 19.0), pv([-7, -4, 5, -5, 13, 0, 12, SOLE, -8, SOLE]), col.darkened(0.2), RIM)
	var torso: EnemyPart = poly(pelvis, "Torso", Vector2.ZERO, pv([-15, 2, -19, -20, -13, -36, 6, -40, 17, -30, 15, -8, 9, 3]), PLATE, RIM)
	poly(torso, "Tabard", Vector2.ZERO, pv([-8, -2, 9, -2, 7, 16, -1, 11, -9, 16]), CLOTH, Color(0, 0, 0, 0), "")
	var back_arm: EnemyPart = limb(torso, "BackArm", Vector2(-13.0, -28.0), 16.0, 10.0, 9.0, PLATE_FAR, RIM, "r", true)
	var back_fore: EnemyPart = limb(back_arm, "BackFore", Vector2(0.0, 16.0), 15.0, 9.0, 8.0, PLATE_FAR, RIM)
	var maul: EnemyPart = joint(back_fore, "Maul", Vector2(0.0, 15.0), "r")
	limb(maul, "Haft", Vector2(0.0, -4.0), 24.0, 4.0, 4.0, CLOTH.lightened(0.2), RIM)
	poly(maul, "MaulHead", Vector2(0.0, 22.0), pv([-9, -7, 9, -7, 10, 7, -10, 7]), STEEL_DARK, RIM, "")
	disc(torso, "Pauldron", Vector2(-11.0, -30.0), 10.0, STEEL_DARK, RIM, "")
	var head: EnemyPart = poly(torso, "Head", Vector2(0.0, -40.0), pv([-10, 4, -11, -11, -4, -18, 8, -17, 13, -8, 12, 5]), STEEL, RIM)
	poly(head, "Slit", Vector2.ZERO, pv([0, -8, 13, -9, 12, -4, 0, -3]), Color("0a070f"), Color(0, 0, 0, 0), "")
	eye(head, "Eye", Vector2(8.0, -6.5), 2.4)
	poly(head, "Crest", Vector2.ZERO, pv([-9, -13, -3, -25, 9, -24, 14, -16, 4, -18]), BRONZE, Color.WHITE, "")
	var shield_arm: EnemyPart = limb(torso, "ShieldArm", Vector2(8.0, -24.0), 14.0, 10.0, 9.0, PLATE, RIM)
	var shield: EnemyPart = joint(body, "Shield", Vector2(21.0, -37.0), "pr")
	poly(shield, "Slab", Vector2.ZERO, pv([-8, -34, 4, -39, 16, -33, 17, 20, 6, 35, -7, 24]), STEEL_DARK, RIM, "")
	poly(shield, "Face", Vector2.ZERO, pv([-3, -29, 4, -32, 12, -28, 13, 17, 5, 28, -3, 20]), STEEL, Color(0, 0, 0, 0), "")
	stroke(shield, "Edge", pv([4, -39, 16, -33, 17, 20, 6, 35]), 2.6, BRONZE)
	stroke(shield, "BandA", pv([-6, -16, 15, -13]), 3.0, BRONZE.darkened(0.15))
	stroke(shield, "BandB", pv([-6, 8, 15, 11]), 3.0, BRONZE.darkened(0.15))
	disc(shield, "Boss", Vector2(6.0, -3.0), 6.0, BRONZE, Color.WHITE, "")
	shield_arm.rotation = 0.0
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
		&"windup":
			_strike(smoothstep(0.0, 1.0, t / 0.34), 0.0)
		&"attack":
			var u: float = t / 0.46
			_strike(1.0, smoothstep(0.12, 0.34, u))
		&"hurt":
			_hurt(t / 0.26)
		&"death":
			_death(t / 0.95)


func _apply(bob: float, lean: float, shield_at: Vector2, shield_rot: float, arm: float, fore: float, feet: Array[Vector2]) -> void:
	shift("Pelvis", Vector2(0.0, bob))
	rot("Torso", lean)
	rot("Head", -lean * 0.6)
	shift("Shield", shield_at + Vector2(0.0, bob))
	rot("Shield", shield_rot)
	rot("ShieldArm", along(0.35))
	rot("BackArm", along(arm))
	rot("BackFore", fore - arm)
	rot("Maul", 0.0)
	leg("BackThigh", "BackCalf", "BackFoot", feet[0], Vector2(1.0, -0.1))
	leg("FrontThigh", "FrontCalf", "FrontFoot", feet[1], Vector2(1.0, -0.1))


func _stance() -> Array[Vector2]:
	return [Vector2(root.leg_rest_x[0], -SOLE), Vector2(root.leg_rest_x[1], -SOLE)]


func _idle(u: float) -> void:
	var a: float = u * TAU
	var breathe: float = sin(a * 2.0)
	_apply(breathe * 0.8, 0.04 + breathe * 0.01, Vector2.ZERO, 0.0, 2.0, 1.4, _stance())


func _walk(u: float) -> void:
	var a: float = u * TAU
	var feet: Array[Vector2] = []
	for i in 2:
		var g: Vector2 = gait(i, u)
		feet.append(Vector2(root.leg_rest_x[i] + g.x, -SOLE - g.y))
	_apply(-absf(sin(a)) * 2.0, 0.09, Vector2(1.5 * sin(a * 2.0), 0.0), 0.03 * sin(a), 2.0 + 0.2 * sin(a), 1.4, feet)


## coil draws the shield back and raises the maul; strike drives the shield forward.
func _strike(coil: float, strike: float) -> void:
	var rear: float = coil * (1.0 - strike)
	_apply(coil * 2.5, -0.16 * rear + 0.26 * strike, Vector2(-9.0 * rear + 15.0 * strike, -3.0 * rear),
		-0.18 * rear + 0.14 * strike, lerpf(2.0, lerpf(3.9, 0.9, strike), coil), lerpf(1.4, lerpf(4.4, 0.6, strike), coil), _stance())
	move("Body", Vector2(-4.0 * rear + 8.0 * strike, 0.0))


func _hurt(u: float) -> void:
	var k: float = 1.0 - u
	_apply(k * 1.5, 0.04 - 0.14 * k, Vector2(-4.0 * k, 0.0), -0.08 * k, 2.0 + 0.4 * k, 1.4, _stance())
	move("Body", Vector2(-3.0 * k, 0.0))


func _death(u: float) -> void:
	var fall: float = smoothstep(0.0, 1.0, u)
	_apply(8.0 * fall, 0.04 - 0.35 * fall, Vector2(8.0 * fall, 14.0 * fall), 1.3 * fall, 2.0 + 0.9 * fall, 1.4 + 0.6 * fall, _stance())
	rot("Body", -0.7 * fall)
	move("Body", Vector2(0.0, 5.0 * fall))
