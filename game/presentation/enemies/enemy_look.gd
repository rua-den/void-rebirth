class_name EnemyLook
extends RefCounted
## Base for the code-drawn enemy bodies. A look paints one pose onto a CanvasItem in feet-origin
## local space, facing +X (the view mirrors for -X). Looks hold no gameplay state: the view feeds
## them a pose (walk feet, attack progress, flash, enrage) and they draw outlined geometry in the
## same black-outline + accent-rim idiom as the player's stickman rig.

const OUTLINE: Color = VoidTokens.OUTLINE
const EYE_CALM: Color = VoidTokens.ENEMY_EYE
const EYE_RAGE: Color = VoidTokens.ENEMY_ENRAGED
const LIGHT_DIR: Vector2 = Vector2(-0.55, -0.83)

var canvas: CanvasItem
var dry: bool = false
var bounds: Rect2 = Rect2()
var _has_bounds: bool = false

# Pose, written by EnemyView each frame.
var clock: float = 0.0
var flash: float = 0.0
var attack: float = -1.0
var hurt: float = 0.0
var enrage: float = 0.0
var burst: float = -1.0
var moving: float = 0.0
var phase: float = 0.0
var feet: PackedVector2Array = PackedVector2Array()
## Per-actor brightness offset so overlapping bodies of one kind stay separable.
var tone: float = 0.0


# --- Per-look constants (overridden) ---------------------------------------------------------
func height() -> float:
	return 70.0


func bar_width() -> float:
	return 36.0


func cycle_length() -> float:
	return 34.0


func duty() -> float:
	return 0.6


func lift() -> float:
	return 6.0


func leg_phases() -> Array[float]:
	return [0.0, 0.5]


func leg_rest_x() -> Array[float]:
	return [0.0, 0.0]


func attack_duration() -> float:
	return 0.45


func death_duration() -> float:
	return 0.75


func death_rotation() -> float:
	return 1.45


func shadow_radius() -> Vector2:
	return Vector2(22.0, 6.0)


## Ankle height above the ground so the sole of the foot sits on the feet pivot.
func sole() -> float:
	return 4.5


func lunge() -> float:
	return 6.0


func paint() -> void:
	pass


# --- Pose helpers ----------------------------------------------------------------------------
func foot(i: int) -> Vector2:
	var rest: Array[float] = leg_rest_x()
	var off: Vector2 = feet[i] if i < feet.size() else Vector2.ZERO
	return Vector2(rest[i] + off.x, -off.y - sole())


## 0 at rest, rises to 1 across the strike and falls back: the weight of the attack pose.
func atk_weight() -> float:
	if attack < 0.0:
		return 0.0
	return smoothstep(0.0, 0.1, attack) * (1.0 - smoothstep(0.5, 1.0, attack))


## 0 while the weapon is raised, 1 when it lands.
func atk_swing() -> float:
	if attack < 0.0:
		return 0.0
	return smoothstep(0.06, 0.34, attack)


func eye_color() -> Color:
	return EYE_CALM.lerp(EYE_RAGE, enrage)


# --- Drawing primitives ----------------------------------------------------------------------
func fc(c: Color) -> Color:
	var toned: Color = c.lightened(tone) if tone >= 0.0 else c.darkened(-tone)
	return toned.lerp(Color(1.0, 1.0, 1.0, c.a), flash * 0.85)


func _ext(p: Vector2, r: float = 0.0) -> void:
	var box := Rect2(p - Vector2(r, r), Vector2(r, r) * 2.0)
	if not _has_bounds:
		bounds = box
		_has_bounds = true
	else:
		bounds = bounds.merge(box)


func reset_bounds() -> void:
	_has_bounds = false
	bounds = Rect2()


func limb(a: Vector2, b: Vector2, w: float, col: Color, rim: Color = Color(0, 0, 0, 0)) -> void:
	_ext(a, w * 0.5)
	_ext(b, w * 0.5)
	if dry:
		return
	canvas.draw_line(a, b, fc(OUTLINE), w + 3.2, true)
	canvas.draw_circle(a, w * 0.5 + 1.6, fc(OUTLINE), true, -1.0, true)
	canvas.draw_circle(b, w * 0.5 + 1.6, fc(OUTLINE), true, -1.0, true)
	canvas.draw_line(a, b, fc(col), w, true)
	canvas.draw_circle(a, w * 0.5, fc(col), true, -1.0, true)
	canvas.draw_circle(b, w * 0.5, fc(col), true, -1.0, true)
	if rim.a > 0.0:
		var d: Vector2 = (b - a)
		if d.length() > 0.01:
			var n: Vector2 = Vector2(d.y, -d.x).normalized()
			if n.dot(LIGHT_DIR) < 0.0:
				n = -n
			var o: Vector2 = n * w * 0.26
			canvas.draw_line(a + o, b + o, fc(rim), maxf(1.0, w * 0.2), true)


func disc(c: Vector2, r: float, col: Color, rim: Color = Color(0, 0, 0, 0)) -> void:
	_ext(c, r)
	if dry:
		return
	canvas.draw_circle(c, r + 1.6, fc(OUTLINE), true, -1.0, true)
	canvas.draw_circle(c, r, fc(col), true, -1.0, true)
	if rim.a > 0.0:
		canvas.draw_arc(c, r - 0.7, -2.9, -1.0, 10, fc(rim), maxf(1.0, r * 0.14), true)


func poly(pts: PackedVector2Array, col: Color, rim: Color = Color(0, 0, 0, 0)) -> void:
	for p: Vector2 in pts:
		_ext(p)
	if dry or pts.size() < 3:
		return
	var closed: PackedVector2Array = pts.duplicate()
	closed.append(pts[0])
	canvas.draw_colored_polygon(pts, fc(col))
	canvas.draw_polyline(closed, fc(OUTLINE), 3.0, true)
	if rim.a > 0.0:
		var area: float = 0.0
		for i in pts.size():
			var a: Vector2 = pts[i]
			var b: Vector2 = pts[(i + 1) % pts.size()]
			area += a.x * b.y - b.x * a.y
		var sign_dir: float = 1.0 if area > 0.0 else -1.0
		for i in pts.size():
			var a: Vector2 = pts[i]
			var b: Vector2 = pts[(i + 1) % pts.size()]
			var e: Vector2 = b - a
			if e.length() < 1.5:
				continue
			var n: Vector2 = Vector2(e.y, -e.x).normalized() * -sign_dir
			if n.dot(LIGHT_DIR) > 0.3:
				var inset: Vector2 = -n * 1.2
				canvas.draw_line(a + inset, b + inset, fc(rim), 1.5, true)


func line(pts: PackedVector2Array, col: Color, w: float) -> void:
	for p: Vector2 in pts:
		_ext(p, w * 0.5)
	if dry or pts.size() < 2:
		return
	canvas.draw_polyline(pts, fc(col), w, true)


func glow(c: Vector2, r: float, col: Color, strength: float = 1.0) -> void:
	if dry:
		return
	canvas.draw_circle(c, r * 2.8, Color(col.r, col.g, col.b, 0.10 * strength), true, -1.0, true)
	canvas.draw_circle(c, r * 1.8, Color(col.r, col.g, col.b, 0.20 * strength), true, -1.0, true)


func eye(c: Vector2, r: float) -> void:
	_ext(c, r)
	if dry:
		return
	var col: Color = eye_color()
	glow(c, r, col)
	canvas.draw_circle(c, r, col, true, -1.0, true)
	canvas.draw_circle(c, r * 0.5, Color(1, 1, 1, 0.9).lerp(col, 0.25), true, -1.0, true)


## Two-bone IK. Picks the knee solution that bends toward `pref`.
func ik(hip: Vector2, target: Vector2, l1: float, l2: float, pref: Vector2) -> Vector2:
	var d: Vector2 = target - hip
	var dist: float = clampf(d.length(), absf(l1 - l2) + 0.05, l1 + l2 - 0.05)
	if d.length() < 0.001:
		d = Vector2(0, 1)
	var dir: Vector2 = d.normalized()
	var a: float = (l1 * l1 - l2 * l2 + dist * dist) / (2.0 * dist)
	var h: float = sqrt(maxf(l1 * l1 - a * a, 0.0))
	var perp: Vector2 = Vector2(-dir.y, dir.x)
	var k1: Vector2 = hip + dir * a + perp * h
	var k2: Vector2 = hip + dir * a - perp * h
	return k1 if (k1 - hip).dot(pref) > (k2 - hip).dot(pref) else k2


## Draws a two-bone leg; returns the clamped ankle so a foot can sit on it.
func leg(hip: Vector2, target: Vector2, l1: float, l2: float, w: float, col: Color, rim: Color, pref: Vector2) -> Vector2:
	var knee: Vector2 = ik(hip, target, l1, l2, pref)
	var shin: Vector2 = target - knee
	var ankle: Vector2 = knee + shin.normalized() * minf(shin.length(), l2) if shin.length() > 0.001 else target
	limb(hip, knee, w, col, rim)
	limb(knee, ankle, w * 0.88, col, rim)
	return ankle


static func ang(a: float, l: float) -> Vector2:
	return Vector2(cos(a), sin(a)) * l
