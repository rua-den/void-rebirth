extends EnemyLook
## Brute: a heavy, slow, bulky mass. Tiny head sunk between huge spiked shoulders, a barrel belly,
## stubby thick legs and two oversized fists that hang near the ground.

const HIDE: Color = Color("493a63")
const HIDE_DARK: Color = Color("2c2240")
const PLATE: Color = Color("5d4c78")
const BONE: Color = Color("e2d8c6")
const RIM: Color = Color("b69be6")


func height() -> float:
	return 120.0


func bar_width() -> float:
	return 58.0


func cycle_length() -> float:
	return 50.0


func duty() -> float:
	return 0.66


func lift() -> float:
	return 8.0


func leg_rest_x() -> Array[float]:
	return [-6.0, 0.0]


func attack_duration() -> float:
	return 0.85


func death_duration() -> float:
	return 1.1


func death_rotation() -> float:
	return 1.3


func shadow_radius() -> Vector2:
	return Vector2(46.0, 10.0)


func sole() -> float:
	return 7.0


func lunge() -> float:
	return 8.0


func paint() -> void:
	var step: float = sin(phase * TAU)
	var bob: float = -absf(step) * 3.0 * moving + sin(clock * 1.8) * 1.2
	var a_w: float = atk_weight()
	var strike: float = atk_swing()
	var slam: float = a_w * strike
	var hip: Vector2 = Vector2(-2.0, -42.0 + bob * 0.5 + slam * 4.0)
	var sh: Vector2 = Vector2(6.0 + slam * 6.0, -84.0 + bob + slam * 9.0)
	var sway: float = step * 0.22 * moving + sin(clock * 1.8) * 0.04
	_leg(0, hip, HIDE_DARK)
	# Far arm, swung out behind the body so both fists stay readable.
	_arm(sh + Vector2(-26.0, 6.0), 1.95 - sway, 1.55 - sway, HIDE_DARK, a_w, -0.3)
	# Barrel torso with a heavy belly.
	poly(PackedVector2Array([
		hip + Vector2(-24, 4), sh + Vector2(-40, 14), sh + Vector2(-36, -4), sh + Vector2(-16, -14),
		sh + Vector2(12, -14), sh + Vector2(34, -4), sh + Vector2(40, 14), sh + Vector2(46, 30),
		hip + Vector2(40, -4), hip + Vector2(26, 8), hip + Vector2(8, 10),
	]), HIDE, RIM)
	poly(PackedVector2Array([
		hip + Vector2(-14, 4), hip + Vector2(-18, -22), hip + Vector2(20, -24), hip + Vector2(34, -4), hip + Vector2(16, 8),
	]), HIDE.lightened(0.10), RIM.darkened(0.35))
	line(PackedVector2Array([hip + Vector2(-12, -6), hip + Vector2(6, -1), hip + Vector2(28, -7)]), HIDE_DARK, 2.2)
	line(PackedVector2Array([hip + Vector2(-12, -15), hip + Vector2(8, -10), hip + Vector2(28, -16)]), HIDE_DARK, 2.2)
	poly(PackedVector2Array([hip + Vector2(-24, 0), hip + Vector2(30, -2), hip + Vector2(32, 12), hip + Vector2(-22, 14)]), PLATE, RIM)
	disc(hip + Vector2(4, 6), 5.0, Color("c9a23c"), Color("f3dc8a"))
	_leg(1, hip, HIDE)
	# Back pauldron with spikes.
	poly(PackedVector2Array([
		sh + Vector2(-44, 10), sh + Vector2(-42, -8), sh + Vector2(-26, -16), sh + Vector2(-14, -6), sh + Vector2(-18, 10),
	]), PLATE, RIM)
	for k in 3:
		var b: Vector2 = sh + Vector2(-40.0 + k * 9.0, -9.0 - k * 2.0)
		poly(PackedVector2Array([b + Vector2(-4, 0), b + Vector2(1.0 + k, -15.0 - k * 2.0), b + Vector2(5, 0)]), BONE, Color("fffaf0"))
	# Near arm, then the front pauldron, then the head on top so it is never buried.
	_arm(sh + Vector2(20.0, 8.0), 1.12 + sway, 1.3 + sway, HIDE, a_w, 0.0)
	poly(PackedVector2Array([
		sh + Vector2(4, 2), sh + Vector2(10, -12), sh + Vector2(26, -13), sh + Vector2(36, 0), sh + Vector2(30, 14), sh + Vector2(10, 14),
	]), PLATE, RIM)
	for k in 2:
		var b2: Vector2 = sh + Vector2(15.0 + k * 11.0, -11.0)
		poly(PackedVector2Array([b2 + Vector2(-4, 1), b2 + Vector2(1, -11.0 - k * 2.0), b2 + Vector2(5, 1)]), BONE, Color.WHITE)
	var hd: Vector2 = sh + Vector2(24.0 + slam * 4.0, -16.0)
	disc(hd, 12.5, HIDE.lightened(0.07), RIM)
	poly(PackedVector2Array([hd + Vector2(-10, -4), hd + Vector2(6, -10), hd + Vector2(16, -4), hd + Vector2(6, -1), hd + Vector2(-9, 1)]), HIDE_DARK)
	poly(PackedVector2Array([hd + Vector2(6, 8), hd + Vector2(9, 5), hd + Vector2(12, 17)]), BONE, Color.WHITE)
	poly(PackedVector2Array([hd + Vector2(-1, 9), hd + Vector2(3, 6), hd + Vector2(3, 15)]), BONE, Color.WHITE)
	eye(hd + Vector2(7.0, -2.0), 3.2)


func _leg(i: int, hip: Vector2, col: Color) -> void:
	var ankle: Vector2 = leg(hip + Vector2(i * 6.0 - 4.0, 2.0), foot(i), 25.0, 25.0, 18.0, col, RIM, Vector2(1.0, -0.1))
	poly(PackedVector2Array([
		ankle + Vector2(-10, -4), ankle + Vector2(8, -6), ankle + Vector2(19, 1), ankle + Vector2(18, 6.5), ankle + Vector2(-10, 6.5),
	]), col.darkened(0.1), RIM)


func _arm(shoulder: Vector2, up_a: float, fo_a: float, col: Color, a_w: float, delay: float) -> void:
	if a_w > 0.0:
		# Both fists heave overhead, then crash down in front.
		var sw: float = clampf(atk_swing() + delay, 0.0, 1.0)
		up_a = lerpf(up_a, lerpf(-2.2, 1.15, sw), a_w)
		fo_a = lerpf(fo_a, lerpf(-1.9, 1.05, sw), a_w)
	var elbow: Vector2 = shoulder + ang(up_a, 31.0)
	var hand: Vector2 = elbow + ang(fo_a, 30.0)
	limb(shoulder, elbow, 17.0, col, RIM)
	limb(elbow, hand, 15.0, col, RIM)
	disc(hand + ang(fo_a, 6.0), 14.0, col.lightened(0.05), RIM)
	for k in 3:
		var a: float = fo_a - 0.5 + k * 0.5
		disc(hand + ang(fo_a, 6.0) + ang(a, 13.5), 2.2, BONE.darkened(0.1))
