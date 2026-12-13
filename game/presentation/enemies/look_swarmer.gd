extends EnemyLook
## Swarmer: a low, quick spider-imp. Four spindly legs with knees above the back, a big single
## eye, snapping mandibles and a whipping stinger tail. Reads as a wide, flat scuttler.

const BODY: Color = Color("46306e")
const BELLY: Color = Color("2e2048")
const RIM: Color = Color("9a7fd0")
const CLAW: Color = Color("d9ccee")
const HIP_X: Array[float] = [-9.0, -2.0, 6.0, 13.0]
const REST_X: Array[float] = [-30.0, -15.0, 13.0, 31.0]


func height() -> float:
	return 45.0


func bar_width() -> float:
	return 30.0


func cycle_length() -> float:
	return 20.0


func duty() -> float:
	return 0.55


func lift() -> float:
	return 8.0


func leg_phases() -> Array[float]:
	return [0.0, 0.5, 0.5, 0.0]


func leg_rest_x() -> Array[float]:
	return REST_X


func attack_duration() -> float:
	return 0.3


func death_duration() -> float:
	return 0.55


func death_rotation() -> float:
	return 2.6


func shadow_radius() -> Vector2:
	return Vector2(23.0, 5.0)


func sole() -> float:
	return 2.6


func lunge() -> float:
	return 11.0


func paint() -> void:
	var chatter: float = sin(clock * 30.0) * (0.35 + 0.65 * moving)
	var bob: float = -absf(sin(phase * TAU * 2.0)) * 1.6 * moving + sin(clock * 9.0) * 0.5
	var body_c: Vector2 = Vector2(0.0, -25.0 + bob)
	var a_w: float = atk_weight()
	var strike: float = atk_swing() * a_w
	# Far-side legs first (darker), then the body, then the near legs.
	for i in [1, 3]:
		_leg(i, body_c, BELLY)
	# Stinger tail: sways at idle, whips over the back on attack.
	var tail_a: float = -2.9 + sin(clock * 4.0) * 0.14 + a_w * (1.1 - strike * 1.9)
	var t0: Vector2 = body_c + Vector2(-17.0, -3.0)
	var t1: Vector2 = t0 + ang(tail_a, 12.0)
	var t2: Vector2 = t1 + ang(tail_a + 0.4 + a_w * 0.4, 9.0)
	var t3: Vector2 = t2 + ang(tail_a + 1.5, 7.0)
	limb(t0, t1, 7.0, BODY, RIM)
	limb(t1, t2, 5.0, BODY, RIM)
	limb(t2, t3, 2.6, Color("e2c8ff"))
	# Abdomen + thorax.
	poly(PackedVector2Array([
		body_c + Vector2(-23, 1), body_c + Vector2(-19, -8), body_c + Vector2(-8, -12),
		body_c + Vector2(6, -11), body_c + Vector2(16, -6), body_c + Vector2(17, 3),
		body_c + Vector2(8, 9), body_c + Vector2(-8, 10), body_c + Vector2(-19, 8),
	]), BODY, RIM)
	poly(PackedVector2Array([
		body_c + Vector2(-17, 5), body_c + Vector2(-6, 8), body_c + Vector2(8, 7), body_c + Vector2(14, 2), body_c + Vector2(0, 4),
	]), BELLY)
	for sx: float in [-14.0, -5.0, 4.0]:
		poly(PackedVector2Array([
			body_c + Vector2(sx - 3.0, -9.5), body_c + Vector2(sx + 1.0, -17.0 - sx * 0.04), body_c + Vector2(sx + 4.0, -9.5),
		]), BODY, RIM)
	line(PackedVector2Array([body_c + Vector2(-18, -3), body_c + Vector2(-4, -6), body_c + Vector2(9, -4)]), RIM.darkened(0.25), 1.2)
	# Head, eye and mandibles.
	var head: Vector2 = body_c + Vector2(19.0 + strike * 3.0, 0.0)
	disc(head, 9.5, BODY, RIM)
	poly(PackedVector2Array([head + Vector2(-5, -8), head + Vector2(-8, -14), head + Vector2(-1, -9)]), BODY, RIM)
	poly(PackedVector2Array([head + Vector2(1, -9), head + Vector2(2, -15), head + Vector2(6, -8)]), BODY, RIM)
	eye(head + Vector2(3.0, -2.0), 4.2)
	var gape: float = 0.35 + (0.9 * a_w if attack >= 0.0 else 0.0) + chatter * 0.12
	for s: float in [-1.0, 1.0]:
		var root: Vector2 = head + Vector2(7.0, 4.0 + s * 1.5)
		var mid: Vector2 = root + ang(s * gape * 0.8, 9.0)
		var tip: Vector2 = mid + ang(-s * 0.9 + s * gape * 0.6, 8.0)
		limb(root, mid, 3.6, CLAW, Color("f0e8ff"))
		limb(mid, tip, 1.8, CLAW)
	for i in [0, 2]:
		_leg(i, body_c, BODY)


func _leg(i: int, body_c: Vector2, col: Color) -> void:
	var hip: Vector2 = body_c + Vector2(HIP_X[i], 2.0)
	var ankle: Vector2 = leg(hip, foot(i), 20.0, 18.0, 3.8, col, RIM, Vector2(0.0, -1.0))
	limb(ankle, ankle + Vector2(2.5, 1.0), 2.6, CLAW)
