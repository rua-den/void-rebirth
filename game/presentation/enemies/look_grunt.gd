extends EnemyLook
## Grunt: a hunched brawler. Forward-slung head sunk between a humped, spiked back, long
## dangling arms and a chipped slab cleaver. Mid-size, shambling.

const SKIN: Color = Color("4d3d6b")
const SKIN_FAR: Color = Color("30264a")
const RAG: Color = Color("2a2030")
const RIM: Color = Color("a58ad8")
const STEEL: Color = Color("8a8498")
const STEEL_DARK: Color = Color("4b4658")


func height() -> float:
	return 70.0


func bar_width() -> float:
	return 38.0


func cycle_length() -> float:
	return 30.0


func duty() -> float:
	return 0.6


func lift() -> float:
	return 6.0


func leg_rest_x() -> Array[float]:
	return [-6.0, 0.0]


func attack_duration() -> float:
	return 0.5


func death_duration() -> float:
	return 0.8


func shadow_radius() -> Vector2:
	return Vector2(25.0, 6.5)


func lunge() -> float:
	return 9.0


func paint() -> void:
	var step: float = sin(phase * TAU)
	var bob: float = -absf(step) * 2.2 * moving + sin(clock * 2.6) * 0.8
	var a_w: float = atk_weight()
	var strike: float = atk_swing()
	var hip: Vector2 = Vector2(-3.0, -29.0 + bob * 0.6)
	var sh: Vector2 = Vector2(9.0 + a_w * (strike * 5.0 - 4.0), -52.0 + bob + a_w * strike * 3.0)
	# Far leg and far arm.
	_leg(0, hip, SKIN_FAR)
	var arm_sway: float = step * 0.35 * moving + sin(clock * 2.6) * 0.05
	_arm(sh + Vector2(-5.0, 1.0), 1.1 - arm_sway, 0.8 - arm_sway * 0.5, SKIN_FAR, false, 0.0)
	# Loin rags.
	poly(PackedVector2Array([
		hip + Vector2(-8, -3), hip + Vector2(10, -3), hip + Vector2(12, 12 + step * 1.0), hip + Vector2(2, 9),
		hip + Vector2(-3, 14), hip + Vector2(-9, 8),
	]), RAG, RIM.darkened(0.45))
	# Torso with the hump.
	poly(PackedVector2Array([
		hip + Vector2(-8, 1), sh + Vector2(-20, 14), sh + Vector2(-17, -1), sh + Vector2(-8, -9),
		sh + Vector2(5, -7), sh + Vector2(10, 1), sh + Vector2(9, 14), hip + Vector2(11, -1),
	]), SKIN, RIM)
	# Spine spikes on the hump.
	for k in 3:
		var base: Vector2 = sh + Vector2(-16.0 + k * 7.5, 3.0 - k * 5.5)
		poly(PackedVector2Array([base, base + Vector2(-7.0, -9.0 - k), base + Vector2(2.0, -3.0)]), STEEL_DARK, RIM)
	line(PackedVector2Array([sh + Vector2(-14, 8), sh + Vector2(-2, 12), hip + Vector2(8, 2)]), SKIN_FAR, 1.6)
	# Head: forward and low with an underbite.
	var hd: Vector2 = sh + Vector2(10.0 + a_w * strike * 3.0, -5.0)
	disc(hd, 8.2, SKIN, RIM)
	poly(PackedVector2Array([hd + Vector2(-1, 3), hd + Vector2(8, 2), hd + Vector2(10, 9), hd + Vector2(3, 10)]), SKIN, RIM)
	poly(PackedVector2Array([hd + Vector2(1.5, 7), hd + Vector2(3, 3.5), hd + Vector2(4.5, 7)]), Color("eee6d8"))
	poly(PackedVector2Array([hd + Vector2(-3, -6), hd + Vector2(-1, -14), hd + Vector2(3, -7)]), STEEL_DARK, RIM)
	eye(hd + Vector2(4.0, -2.0), 3.0)
	line(PackedVector2Array([hd + Vector2(0.5, -5.8), hd + Vector2(7.5, -3.5)]), OUTLINE, 2.0)
	# Near leg and near arm with the cleaver.
	_leg(1, hip, SKIN)
	_arm(sh + Vector2(2.0, 2.0), 1.15 + arm_sway, 0.75 + arm_sway * 0.5, SKIN, true, a_w)


func _leg(i: int, hip: Vector2, col: Color) -> void:
	var f: Vector2 = foot(i)
	var ankle: Vector2 = leg(hip + Vector2(0.0, 1.0), f, 16.0, 17.0, 8.5, col, RIM, Vector2(1.0, -0.1))
	poly(PackedVector2Array([
		ankle + Vector2(-5, -2), ankle + Vector2(3, -3), ankle + Vector2(10, 1), ankle + Vector2(9, 4.5), ankle + Vector2(-5, 4.5),
	]), col.darkened(0.15), RIM)


func _arm(shoulder: Vector2, up_a: float, fo_a: float, col: Color, weapon: bool, a_w: float) -> void:
	var swing: float = atk_swing()
	if weapon and a_w > 0.0:
		# Overhead chop: raised behind the head, slammed down in front.
		up_a = lerpf(up_a, lerpf(-2.35, 0.55, swing), a_w)
		fo_a = lerpf(fo_a, lerpf(-1.3, 0.4, swing), a_w)
	var elbow: Vector2 = shoulder + ang(up_a, 17.0)
	var hand: Vector2 = elbow + ang(fo_a, 18.0)
	limb(shoulder, elbow, 7.2, col, RIM)
	limb(elbow, hand, 6.4, col, RIM)
	if weapon:
		var wa: float = fo_a + 0.55
		var grip: Vector2 = hand
		limb(grip - ang(wa, 3.0), grip + ang(wa, 10.0), 3.6, STEEL_DARK)
		var base: Vector2 = grip + ang(wa, 7.0)
		var d: Vector2 = ang(wa, 1.0)
		var n: Vector2 = Vector2(-d.y, d.x)
		poly(PackedVector2Array([
			base + n * -3.0, base + d * 7.0 + n * -6.0, base + d * 19.0 + n * -7.0, base + d * 21.0 + n * 2.0,
			base + d * 16.0 + n * 6.0, base + d * 11.0 + n * 3.5, base + d * 5.5 + n * 6.5, base + n * 3.5,
		]), STEEL, Color("e6e0f2"))
		line(PackedVector2Array([base + d * 8.0 + n * -4.0, base + d * 18.0 + n * -5.0]), Color("f3eefa"), 1.1)
	else:
		poly(PackedVector2Array([hand + Vector2(-3, -3), hand + Vector2(4, -2), hand + Vector2(5, 5), hand + Vector2(-2, 5)]), col, RIM)
