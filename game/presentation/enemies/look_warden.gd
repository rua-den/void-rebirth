extends EnemyLook
## Hollow Warden: a towering, crowned and horned armoured husk with a hollow chest that holds a
## glowing void core, a torn cape and a huge jagged greatblade. Enraged: eyes, core, horns and
## blade turn VoidTokens.ENEMY_ENRAGED, extra horns grow and flames lick off the shoulders.

const ARMOR: Color = Color("2a2238")
const ARMOR_LIGHT: Color = Color("3d3252")
const ARMOR_FAR: Color = Color("1c1626")
const TRIM: Color = VoidTokens.ENEMY_RIM
const RIM: Color = Color("a58fd8")
const CAPE: Color = Color("3a1f4f")
const CAPE_DEEP: Color = Color("1f1230")
const BONE: Color = Color("d8cdbb")
const BLADE: Color = Color("6e6a84")


func height() -> float:
	return 200.0


func bar_width() -> float:
	return 96.0


func cycle_length() -> float:
	return 100.0


func duty() -> float:
	return 0.64


func lift() -> float:
	return 14.0


func leg_rest_x() -> Array[float]:
	return [-12.0, 2.0]


func attack_duration() -> float:
	return 0.95


func death_duration() -> float:
	return 1.6


func death_rotation() -> float:
	return 1.1


func shadow_radius() -> Vector2:
	return Vector2(78.0, 16.0)


func sole() -> float:
	return 9.0


func lunge() -> float:
	return 14.0


func _hot(base: Color, amount: float = 1.0) -> Color:
	return base.lerp(EYE_RAGE, enrage * amount)


func paint() -> void:
	var step: float = sin(phase * TAU)
	var breath: float = sin(clock * 1.6)
	var bob: float = -absf(step) * 3.5 * moving + breath * 1.2
	var a_w: float = atk_weight()
	var strike: float = atk_swing()
	var slam: float = a_w * strike
	var roar: float = 0.0
	if burst >= 0.0:
		roar = sin(clampf(burst, 0.0, 1.0) * PI)
	var hip: Vector2 = Vector2(-4.0, -86.0 + bob * 0.5 + slam * 5.0)
	var sh: Vector2 = Vector2(8.0 + slam * 8.0 - roar * 4.0, -142.0 + bob + slam * 8.0 + roar * 3.0)
	if enrage > 0.0:
		_halo(sh)
		_flames(sh)
	_cape(sh, step)
	_leg(0, hip, ARMOR_FAR)
	# Far arm: clenched fist hanging.
	var sway: float = step * 0.12 * moving + breath * 0.02
	var far_up: float = 1.7 - sway - roar * 1.6
	var far_el: Vector2 = sh + Vector2(-16.0, 6.0) + ang(far_up, 42.0)
	var far_hand: Vector2 = far_el + ang(1.5 - sway - roar * 1.2, 40.0)
	limb(sh + Vector2(-16.0, 6.0), far_el, 14.0, ARMOR_FAR, RIM)
	limb(far_el, far_hand, 12.5, ARMOR_FAR, RIM)
	disc(far_hand, 9.0, ARMOR_FAR, RIM)
	# Torso: narrow waist, wide chest.
	poly(PackedVector2Array([
		hip + Vector2(-18, 2), hip + Vector2(-26, -22), sh + Vector2(-32, 12), sh + Vector2(-22, -4),
		sh + Vector2(0, -8), sh + Vector2(24, -4), sh + Vector2(34, 12), hip + Vector2(30, -26), hip + Vector2(20, 2),
	]), ARMOR, RIM)
	# Hollow chest: dark cavity, cage of ribs and the void core.
	var core: Vector2 = Vector2((hip.x + sh.x) * 0.5 + 4.0, hip.y - 34.0)
	poly(PackedVector2Array([
		core + Vector2(-12, -18), core + Vector2(11, -18), core + Vector2(15, 0), core + Vector2(8, 20), core + Vector2(-9, 20), core + Vector2(-15, 0),
	]), Color("0a070f"), _hot(Color("6f4ab0"), 0.8))
	var pulse: float = 0.75 + 0.25 * sin(clock * (3.0 + enrage * 6.0)) + roar * 0.8
	var core_col: Color = _hot(EYE_CALM)
	if not dry:
		glow(core, 10.0 * pulse, core_col, 1.0 + enrage)
		canvas.draw_circle(core, 6.0 * pulse + 1.0, core_col, true, -1.0, true)
		canvas.draw_circle(core, 2.8 * pulse, Color(1, 1, 1, 0.95), true, -1.0, true)
	_ext(core, 12.0)
	for ry in [-11.0, -3.0, 5.0, 13.0]:
		line(PackedVector2Array([core + Vector2(-11.0, ry - 3.0), core + Vector2(0.0, ry + 1.0), core + Vector2(10.0, ry - 3.0)]), BONE.darkened(0.15), 2.0)
	line(PackedVector2Array([core + Vector2(0, -17), core + Vector2(0, 19)]), BONE.darkened(0.3), 2.4)
	# Waist belt and thigh plates.
	poly(PackedVector2Array([hip + Vector2(-17, -3), hip + Vector2(19, -3), hip + Vector2(21, 11), hip + Vector2(-15, 12)]), ARMOR_LIGHT, RIM)
	disc(hip + Vector2(2, 4), 4.5, _hot(Color("b88af0")), Color.WHITE)
	poly(PackedVector2Array([hip + Vector2(-16, 10), hip + Vector2(20, 10), hip + Vector2(14, 34), hip + Vector2(0, 28), hip + Vector2(-12, 36)]), ARMOR_LIGHT, RIM)
	_head(sh, roar)
	_leg(1, hip, ARMOR)
	_pauldron(sh + Vector2(-30.0, 5.0), -1.0)
	# Near arm with the greatblade.
	var shoulder: Vector2 = sh + Vector2(18.0, 4.0)
	var up_a: float = 1.15 + sway * 0.7
	var fo_a: float = 0.7 + sway * 0.7
	var blade_a: float = -1.2
	if a_w > 0.0:
		up_a = lerpf(up_a, lerpf(-2.5, 0.75, strike), a_w)
		fo_a = lerpf(fo_a, lerpf(-2.0, 0.6, strike), a_w)
		blade_a = lerpf(blade_a, lerpf(-2.55, 1.15, strike), a_w)
	elif roar > 0.0:
		up_a = lerpf(up_a, -1.6, roar)
		fo_a = lerpf(fo_a, -1.2, roar)
		blade_a = lerpf(blade_a, -1.65, roar)
	var elbow: Vector2 = shoulder + ang(up_a, 42.0)
	var hand: Vector2 = elbow + ang(fo_a, 44.0)
	limb(shoulder, elbow, 15.0, ARMOR, RIM)
	limb(elbow, hand, 13.5, ARMOR, RIM)
	_blade(hand, blade_a)
	disc(hand, 9.5, ARMOR_LIGHT, RIM)
	_pauldron(sh + Vector2(32.0, 3.0), 1.0)


func _leg(i: int, hip: Vector2, col: Color) -> void:
	var h: Vector2 = hip + Vector2(i * 14.0 - 8.0, 4.0)
	var ankle: Vector2 = leg(h, foot(i), 44.0, 46.0, 16.0, col, RIM, Vector2(1.0, -0.1))
	poly(PackedVector2Array([
		ankle + Vector2(-9, -8), ankle + Vector2(8, -9), ankle + Vector2(23, 1), ankle + Vector2(22, 8), ankle + Vector2(-10, 8),
	]), col.lightened(0.06), RIM)


func _pauldron(at: Vector2, side: float) -> void:
	var s: float = 1.0 + enrage * 0.3
	var pts := PackedVector2Array([
		Vector2(-20, 6), Vector2(-17, -12), Vector2(-2, -20), Vector2(14, -15), Vector2(20, 2), Vector2(9, 12), Vector2(-8, 12),
	])
	for i in pts.size():
		pts[i] = at + pts[i] * 0.85
	poly(pts, ARMOR_LIGHT if side > 0.0 else ARMOR, RIM)
	for k in 3:
		var b: Vector2 = at + Vector2(-11.0 + k * 10.0, -13.0 - k * 1.5)
		var tip: Vector2 = b + Vector2(1.0 + k * 2.0, -(12.0 + k * 3.0) * s)
		poly(PackedVector2Array([b + Vector2(-4, 2), tip, b + Vector2(5, 2)]), _hot(BONE, 0.25), Color.WHITE)
	line(PackedVector2Array([at + Vector2(-14, 2), at + Vector2(0, -7), at + Vector2(15, -1)]), _hot(TRIM, 0.9), 1.6)


func _head(sh: Vector2, roar: float) -> void:
	var hd: Vector2 = sh + Vector2(6.0 + roar * 3.0, -28.0 - roar * 3.0)
	limb(sh + Vector2(0, -2), hd + Vector2(-2, 8), 11.0, ARMOR_FAR)
	# Horns: a long sweeping pair, then extra spikes when enraged.
	var horn_col: Color = BONE.lerp(Color("ffb09a"), enrage * 0.7)
	for s: float in [-1.0, 1.0]:
		var base: Vector2 = hd + Vector2(s * 9.0 + 2.0, -8.0)
		var m1: Vector2 = base + Vector2(s * 11.0, -8.0)
		var m2: Vector2 = m1 + Vector2(s * 4.0 + (-3.0 if s < 0.0 else 4.0), -12.0)
		var m3: Vector2 = m2 + Vector2(-s * 7.0 + (-4.0 if s < 0.0 else 3.0), -9.0 - enrage * 6.0)
		limb(base, m1, 7.0, horn_col.darkened(0.25), horn_col)
		limb(m1, m2, 5.2, horn_col.darkened(0.15), horn_col)
		limb(m2, m3, 3.0, horn_col, Color.WHITE)
	if enrage > 0.0:
		for s: float in [-1.0, 1.0]:
			var b: Vector2 = hd + Vector2(s * 12.0 + 2.0, -2.0)
			var tip: Vector2 = b + Vector2(s * 20.0 * enrage, -3.0 + 6.0 * enrage)
			poly(PackedVector2Array([b + Vector2(0, -4), tip, b + Vector2(0, 4)]), horn_col, Color.WHITE)
	# Helm, void face and eye slits.
	poly(PackedVector2Array([
		hd + Vector2(-13, 2), hd + Vector2(-14, -9), hd + Vector2(-4, -16), hd + Vector2(10, -15), hd + Vector2(16, -5), hd + Vector2(15, 5), hd + Vector2(8, 15), hd + Vector2(-6, 14),
	]), ARMOR_LIGHT, RIM)
	poly(PackedVector2Array([hd + Vector2(-3, -4), hd + Vector2(14, -5), hd + Vector2(13, 6), hd + Vector2(6, 11), hd + Vector2(-3, 8)]), Color("0a070f"))
	var er: float = 2.6 + enrage * 0.9
	eye(hd + Vector2(5.0, -0.5), er)
	eye(hd + Vector2(11.0, -1.0), er * 0.9)
	line(PackedVector2Array([hd + Vector2(0, 8), hd + Vector2(4, 10), hd + Vector2(8, 9), hd + Vector2(12, 10)]), BONE.darkened(0.2), 1.6)
	# Crown: five spikes on a band.
	var crown_col: Color = _hot(Color("b8a2e6"), 0.9)
	poly(PackedVector2Array([hd + Vector2(-13, -9), hd + Vector2(13, -11), hd + Vector2(14, -6), hd + Vector2(-13, -4)]), ARMOR_LIGHT, crown_col)
	for k in 5:
		var cx: float = -10.0 + k * 5.5
		var up: float = 10.0 + (3.0 if k == 2 else 0.0) + enrage * 4.0
		poly(PackedVector2Array([hd + Vector2(cx - 2.6, -9.0), hd + Vector2(cx + 0.4, -9.0 - up), hd + Vector2(cx + 2.8, -9.5)]), crown_col, Color.WHITE)


func _blade(hand: Vector2, a: float) -> void:
	var d: Vector2 = ang(a, 1.0)
	var n: Vector2 = Vector2(-d.y, d.x)
	var edge: Color = _hot(Color("c8c2e0"), 1.0)
	limb(hand - d * 16.0, hand + d * 12.0, 6.0, ARMOR_FAR, RIM)
	poly(PackedVector2Array([hand + d * 8.0 + n * -13.0, hand + d * 8.0 + n * 13.0, hand + d * 12.0 + n * 7.0, hand + d * 12.0 + n * -7.0]), ARMOR_LIGHT, RIM)
	var p0: Vector2 = hand + d * 12.0
	poly(PackedVector2Array([
		p0 + n * -8.0, p0 + d * 30.0 + n * -11.0, p0 + d * 58.0 + n * -9.0, p0 + d * 84.0 + n * -4.0, p0 + d * 100.0,
		p0 + d * 76.0 + n * 9.0, p0 + d * 66.0 + n * 14.0, p0 + d * 40.0 + n * 10.0, p0 + d * 20.0 + n * 12.0, p0 + n * 8.0,
	]), BLADE, edge)
	line(PackedVector2Array([p0 + d * 6.0 + n * -1.0, p0 + d * 90.0]), _hot(Color("2c2840"), 0.4), 2.0)
	if enrage > 0.0 and not dry:
		canvas.draw_polyline(PackedVector2Array([p0 + d * 10.0 + n * -9.0, p0 + d * 58.0 + n * -10.0, p0 + d * 98.0]), Color(EYE_RAGE.r, EYE_RAGE.g, EYE_RAGE.b, 0.55 * enrage), 2.5, true)


func _cape(sh: Vector2, step: float) -> void:
	var t: float = clock * 2.2
	var sway: float = sin(t) * 3.0 + step * 4.0 * moving - moving * 10.0
	var n: int = 6
	var top := PackedVector2Array()
	var bottom := PackedVector2Array()
	for i in n + 1:
		var u: float = float(i) / float(n)
		top.append(sh + Vector2(-26.0 + u * 8.0, -4.0 + u * 20.0))
		var ragged: float = -14.0 if i % 2 == 0 else 6.0
		bottom.append(Vector2(-74.0 + u * 40.0 + sway * (0.5 + u * 0.4), -18.0 + ragged + sin(t + u * 4.0) * 3.0))
	var pts := PackedVector2Array()
	pts.append_array(top)
	bottom.reverse()
	pts.append_array(bottom)
	poly(pts, CAPE.lerp(Color("5a1f33"), enrage * 0.7), _hot(Color("8a5cc8"), 0.8))
	line(PackedVector2Array([top[2], (top[2] + bottom[2]) * 0.5, bottom[2]]), CAPE_DEEP, 2.0)
	line(PackedVector2Array([top[4], (top[4] + bottom[4]) * 0.5, bottom[4]]), CAPE_DEEP, 2.0)


func _halo(sh: Vector2) -> void:
	if dry:
		return
	var pulse: float = 0.85 + 0.15 * sin(clock * 5.0)
	var c := Vector2(sh.x + 4.0, sh.y + 10.0)
	canvas.draw_circle(c, 120.0 * pulse, Color(EYE_RAGE.r, EYE_RAGE.g, EYE_RAGE.b, 0.07 * enrage), true, -1.0, true)
	canvas.draw_circle(c, 84.0 * pulse, Color(EYE_RAGE.r, EYE_RAGE.g, EYE_RAGE.b, 0.10 * enrage), true, -1.0, true)
	canvas.draw_circle(c, 52.0 * pulse, Color(1.0, 0.45, 0.3, 0.12 * enrage), true, -1.0, true)


func _flames(sh: Vector2) -> void:
	if dry:
		return
	for k in 9:
		var x: float = -40.0 + k * 10.0
		var f: float = sin(clock * 9.0 + k * 1.7)
		var g: float = sin(clock * 6.0 + k * 0.9)
		var base: Vector2 = sh + Vector2(x, -4.0 - (k % 2) * 6.0)
		var h: float = 34.0 + 14.0 * absf(f) + (k % 3) * 8.0
		var tip: Vector2 = base + Vector2(f * 6.0 - 3.0, -h)
		var w: float = 6.0
		var bend: Vector2 = base.lerp(tip, 0.5) + Vector2(g * 4.0, 0.0)
		var outer := PackedVector2Array([base + Vector2(-w, 0), bend + Vector2(-w * 0.45, 0), tip, bend + Vector2(w * 0.45, 0), base + Vector2(w, 0)])
		canvas.draw_colored_polygon(outer, Color(1.0, 0.32 + 0.2 * absf(f), 0.18, 0.62 * enrage))
		var inner := PackedVector2Array([base + Vector2(-w * 0.5, 0), base.lerp(tip, 0.72) + Vector2(g * 2.0, 0), base + Vector2(w * 0.5, 0)])
		canvas.draw_colored_polygon(inner, Color(1.0, 0.85, 0.5, 0.55 * enrage))
