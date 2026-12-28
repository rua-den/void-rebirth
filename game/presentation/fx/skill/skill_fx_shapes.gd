extends Node2D
## The drawn (not shaded) pieces: dragon, fists, rocks and embers. Every vertex is a function of a
## part and the tick, with variation hashed from its seed. Two passes share the parts: solid
## shapes, then their light on an additive child.

const Batch := preload("res://game/presentation/enemies/rig/enemy_shape_batch.gd")
const Part := preload("res://game/presentation/fx/skill/skill_fx_part.gd")
const NAMES: Array[StringName] = [
	&"horns", &"fang", &"dragon", &"fist", &"rocks", &"embers", &"bolt", &"page", &"arrow",
	&"lane", &"blades", &"rain", &"rune", &"sigil", &"jaws",
]
const _GRAVITY: float = 760.0
const _DRAGON_JOINTS: int = 26

var parts: Array[Part] = []
var now: float = 0.0
var strength: float = 1.0
var few: bool = false
var _glow := Node2D.new()


func _init() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var additive := CanvasItemMaterial.new()
	additive.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_glow.material = additive
	_glow.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_glow.draw.connect(_paint.bind(_glow, true))
	add_child(_glow)


func refresh() -> void:
	queue_redraw()
	_glow.queue_redraw()


func _draw() -> void:
	_paint(self, false)


func _paint(canvas: Node2D, glow: bool) -> void:
	for part: Part in parts:
		if now < part.start or now >= part.end or (glow and part.spec.get("unlit", false)):
			continue
		match part.spec["k"]:
			&"horns":
				var top := part.ground - Vector2(0, part.body + 9.0)
				for i: int in int(part.spec["count"]):
					var side := -1.0 if i % 2 == 0 else 1.0
					var base := top + Vector2(side * (9 + 10 * floori(i * 0.5)), 0)
					canvas.draw_colored_polygon(PackedVector2Array([base + Vector2(-4, 2), base + Vector2(4, 2),
						base + Vector2(side * 7, -12)]), Color(1.0, 0.38, 0.24, 0.32 if glow else 0.95))
			&"fang":
				var fade := clampf((part.end - now) / 12.0, 0.0, 1.0)
				for side: int in [-1, 1]:
					var axis := Vector2.RIGHT.rotated(part.angle + side * 0.36)
					var tail := part.ground - axis * (26.0 * fade)
					canvas.draw_line(tail, part.ground + Vector2.RIGHT.rotated(part.angle) * 15.0,
						Color(1.0, 0.76, 0.33, fade * (0.32 if glow else 1.0)), 6.0 if glow else 2.5, true)
			&"dragon":
				_dragon(canvas, part, glow)
			&"fist":
				_fist(canvas, part, glow)
			&"rocks":
				_rocks(canvas, part, glow)
			&"embers":
				_embers(canvas, part, glow)

			&"bolt", &"page", &"arrow":
				_flight(canvas, part, glow)
			&"lane", &"blades", &"rain":
				_barrage(canvas, part, glow)
			&"rune", &"sigil", &"jaws":
				_zone(canvas, part, glow)


func _flight(canvas: Node2D, part: Part, glow: bool) -> void:
	var t := part.progress(now)
	var start := part.anchor()
	var heading := start.direction_to(part.endpoint)
	if heading == Vector2.ZERO:
		heading = Vector2.RIGHT
	var at := start.lerp(part.endpoint, t)
	var size := part.extent()
	var fade := (1.0 - smoothstep(0.7, 1.0, t)) * strength
	var tint := Color(part.color_edge if glow else part.color_core, fade * (0.23 if glow else 0.91))
	if part.spec["k"] == &"page" and not glow:
		var xf := Transform2D(part.angle + t * TAU, at)
		var half := size * 0.5
		var tint_edge := Color(part.color_edge, fade * 0.82)
		_quad(canvas, xf, -half, Vector2(half.x, -half.y + 3), half, Vector2(-half.x, half.y + 3), tint_edge)
		for y: float in [-0.45, 0.0, 0.45]:
			Batch.stroke(canvas, PackedVector2Array([xf * Vector2(-half.x * 0.65, y * half.y),
				xf * Vector2(half.x * 0.60, y * half.y)]), false, 1.4, tint)
	else:
		_tracer(canvas, at, heading, size, tint, glow, part.spec["k"] == &"arrow")


static func _tracer(canvas: Node2D, at: Vector2, heading: Vector2, size: Vector2, tint: Color, glow: bool, arrow: bool) -> void:
	var n := heading.orthogonal() * size.y * (2.0 if glow else 0.5)
	var tail := at - heading * size.x
	Batch.quad_shaded(canvas, at + n, at - n, tail - n * 0.17, tail + n * 0.17, tint, tint, Color(tint, 0.0), Color(tint, 0.0))
	if glow:
		return
	if arrow:
		Batch.triangle(canvas, at + heading * (size.y * 2.2), at - heading * size.y + n * 2.3, at - heading * size.y - n * 2.3, tint)
	else:
		Batch.disc(canvas, at, size.y * 0.58, tint)


func _barrage(canvas: Node2D, part: Part, glow: bool) -> void:
	var size := part.extent()
	var t := part.progress(now)
	var tint := Color(part.color_edge if glow else part.color_core, (1.0 - t) * strength * (0.30 if glow else 0.92))
	if part.spec["k"] == &"lane":
		var direction := part.facing()
		var heading := part.anchor() + direction * size.x
		_tracer(canvas, heading, direction, Vector2(size.x, size.y), tint, glow, true)
		return
	var p: Vector4 = part.spec["p"]
	var count := int(p.x) if not few else maxi(3, int(p.x) / 2)
	for i: int in count:
		if part.spec["k"] == &"rain":
			var radial := Vector2.from_angle(_hash(part, i) * TAU) * (sqrt(_hash(part, 40 + i)) * size.x * 0.46)
			var from := part.ground + radial + Vector2(-35, -105) * (1.0 - t)
			_tracer(canvas, from, Vector2(35, 105).normalized(), Vector2(35, 5), tint, glow, true)
		else:
			var progress := 1.0 - t if p.y > 0.5 else t
			var spin := (t - 0.5) * p.z * (1.0 if part.mirrored else -1.0)
			var direction := Vector2.from_angle(part.angle + float(i) / count * TAU + spin)
			var from := part.anchor() + direction * (size.x * 0.5 * progress) - Vector2(0, 19)
			_tracer(canvas, from, direction * (-1.0 if p.y > 0.5 else 1.0), Vector2(28, 5), tint, glow, p.y < 0.5)


func _zone(canvas: Node2D, part: Part, glow: bool) -> void:
	var radius := part.extent().x * 0.5
	var elapsed := maxf(0.0, now - part.start)
	var phase := fposmod(elapsed, maxi(1, part.pulse_ticks))
	var snap := 1.0 - smoothstep(0.0, 8.0 * part.stretch, phase)
	var strength_fade := strength * minf(1.0, (part.end - now) / 12.0)
	var tint := Color(part.color_edge, (0.58 + 0.38 * snap) * strength_fade)
	if glow:
		tint.a *= 0.24
	var width := 7.0 if glow else 2.5
	var outline := PackedVector2Array()
	if part.spec["k"] == &"sigil":
		var half := Vector2(0.62, 0.76) * radius
		for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
			outline.append(part.ground + corner * half)
		Batch.stroke(canvas, outline, true, width, tint)
		var count := maxi(1, roundi((part.end - part.start) / part.pulse_ticks))
		for i: int in count:
			var direction := Vector2.from_angle(i * TAU / count - PI * 0.5)
			var mark := Color(tint, tint.a * (0.25 if elapsed >= (i + 1) * part.pulse_ticks else 1.0))
			Batch.stroke(canvas, PackedVector2Array([part.ground + direction * radius * 0.85,
				part.ground + direction * radius]), false, width, mark)
	elif part.spec["k"] == &"rune":
		for i: int in 28:
			outline.append(part.ground + Vector2.from_angle(i * TAU / 28.0) * radius)
		Batch.stroke(canvas, outline, true, width, tint)
		for i: int in 6:
			var direction := Vector2.from_angle(i * TAU / 6.0)
			var point := part.ground + direction * radius * 0.70
			var tangent := direction.orthogonal()
			Batch.stroke(canvas, PackedVector2Array([point + tangent * 7, point + direction * 9, point - tangent * 7]), false, width, tint)
	else:
		var opening := radius * lerpf(0.13, 0.57, 1.0 - snap)
		for side: float in [-1.0, 1.0]:
			outline.clear()
			for i: int in 11:
				var x := float(i) / 5.0 - 1.0
				outline.append(part.ground + Vector2(x * radius * 0.83,
					side * (opening * (1.0 - x * x) + (5.0 if i % 2 == 0 else -3.0))))
			Batch.stroke(canvas, outline, false, width, tint)


static func _hash(part: Part, index: int) -> float:
	return FxPainter.hash01(part.seed_value, index)


# --- dragon ----------------------------------------------------------------------------------

## A serpent of energy that coils up out of the fist and leaves over the head.
func _dragon(canvas: Node2D, part: Part, glow: bool) -> void:
	var t: float = part.progress(now)
	var size: Vector2 = part.extent()
	var base: Vector2 = part.anchor()
	var side: float = part.facing().x
	var front: float = 1.42 * (1.0 - pow(1.0 - minf(t / 0.8, 1.0), 2.0))
	var points := PackedVector2Array()
	var widths := PackedFloat32Array()
	var alphas := PackedFloat32Array()
	for i: int in _DRAGON_JOINTS:
		var s: float = float(i) / float(_DRAGON_JOINTS - 1)
		var u: float = front - s * 0.86
		if u < 0.0:
			break
		points.append(_dragon_at(base, size, side, u))
		widths.append(size.x * 0.24 * (pow(1.0 - s, 0.65) * 0.9 + 0.1) * (0.75 + 0.25 * smoothstep(0.0, 0.12, s)))
		alphas.append((1.0 - smoothstep(0.98, 1.4, u)) * (1.0 - smoothstep(0.75, 1.0, t)))
	if points.size() < 3:
		return
	if glow:
		_ribbon(canvas, points, widths, alphas, 3.4, Color(part.color_edge, 0.30 * strength), true)
		_ribbon(canvas, points, widths, alphas, 1.5, Color(part.color_edge, 0.35 * strength), true)
		return
	_ribbon(canvas, points, widths, alphas, 1.35, Color(VoidTokens.OUTLINE, 0.85))
	_ribbon(canvas, points, widths, alphas, 1.0, part.color_edge.darkened(0.25))
	_ribbon(canvas, points, widths, alphas, 0.55, part.color_edge.lightened(0.15))
	_ribbon(canvas, points, widths, alphas, 0.2, part.color_core)
	for i: int in range(2, points.size() - 3, 2):
		var along: Vector2 = (points[i - 1] - points[i + 1]).normalized()
		var out: Vector2 = along.orthogonal() * -side
		var foot: Vector2 = points[i] + out * widths[i] * 0.8
		Batch.triangle(canvas, foot + along * widths[i] * 0.45, foot + out * widths[i] * 1.0 - along * widths[i] * 0.9,
			foot - along * widths[i] * 0.5, Color(part.color_core, alphas[i]))
	_dragon_head(canvas, part, points[0], (points[0] - points[2]).normalized(), widths[1] * 1.55, alphas[0], side)


static func _dragon_at(base: Vector2, size: Vector2, side: float, u: float) -> Vector2:
	var swing: float = sin(u * TAU * 1.05 + 0.4) * size.x * (0.55 + 0.45 * minf(u * 2.0, 1.0)) * (1.0 - 0.25 * u)
	return base + Vector2(side * swing, -18.0 - u * size.y * 0.86)


## Horned head, jaw open along its heading.
static func _dragon_head(canvas: Node2D, part: Part, at: Vector2, heading: Vector2, r: float, alpha: float, side: float) -> void:
	if alpha <= 0.01 or heading == Vector2.ZERO:
		return
	var xf := Transform2D(heading.angle(), Vector2.ONE * r, 0.0, at)
	if side < 0.0:
		xf = xf * Transform2D(0.0, Vector2(1.0, -1.0), 0.0, Vector2.ZERO)
	var ink := Color(VoidTokens.OUTLINE, 0.9 * alpha)
	var hide := Color(part.color_edge, alpha)
	var light := Color(part.color_core, alpha)
	for grow: float in [0.28, 0.0]:
		var tint: Color = ink if grow > 0.0 else hide
		# Skull, long snout, lower jaw hanging open, swept horns and a mane.
		Batch.disc(canvas, xf * Vector2(0.0, 0.0), r * (0.95 + grow), tint)
		_quad(canvas, xf, Vector2(0.0, -0.85 - grow), Vector2(2.3 + grow, -0.35 - grow), Vector2(2.35 + grow, 0.12 + grow), Vector2(0.1, 0.35 + grow), tint)
		_quad(canvas, xf, Vector2(-0.2, 0.25 - grow), Vector2(1.65 + grow, 1.0 - grow), Vector2(1.45 + grow, 1.35 + grow), Vector2(-0.35, 0.95 + grow), tint)
		_quad(canvas, xf, Vector2(-0.1 + grow, -0.5), Vector2(-0.5 - grow, -0.9 - grow), Vector2(-2.5 - grow, -1.75 - grow), Vector2(-1.2, -0.75 + grow), light if grow == 0.0 else ink)
		_quad(canvas, xf, Vector2(-0.5, 0.5), Vector2(-0.6, -0.4), Vector2(-2.2 - grow, 0.1), Vector2(-1.9 - grow, 0.8 + grow), tint)
	_quad(canvas, xf, Vector2(0.6, 0.18), Vector2(2.2, 0.0), Vector2(1.9, 0.38), Vector2(0.7, 0.3), light)
	Batch.disc(canvas, xf * Vector2(0.55, -0.3), r * 0.24, Color(1.0, 0.95, 0.55, alpha))
	for whisker: float in [-0.5, 0.35]:
		_quad(canvas, xf, Vector2(2.1, whisker * 0.4), Vector2(1.9, whisker * 0.4), Vector2(0.6, whisker * 3.6), Vector2(-0.4, whisker * 4.4), light)


static func _quad(canvas: Node2D, xf: Transform2D, a: Vector2, b: Vector2, c: Vector2, d: Vector2, color: Color) -> void:
	Batch.quad(canvas, xf * a, xf * b, xf * c, xf * d, color)


## Strip along `points`; `soft` fades it to nothing at both sides.
static func _ribbon(canvas: Node2D, points: PackedVector2Array, widths: PackedFloat32Array, alphas: PackedFloat32Array,
		scale_by: float, color: Color, soft: bool = false) -> void:
	var last := points.size() - 1
	var normals := PackedVector2Array()
	for i: int in points.size():
		normals.append((points[maxi(i - 1, 0)] - points[mini(i + 1, last)]).normalized().orthogonal())
	for i: int in last:
		var a: Vector2 = normals[i] * widths[i] * scale_by
		var b: Vector2 = normals[i + 1] * widths[i + 1] * scale_by
		var ca := Color(color, color.a * alphas[i])
		var cb := Color(color, color.a * alphas[i + 1])
		if soft:
			var za := Color(color, 0.0)
			Batch.quad_shaded(canvas, points[i] + a, points[i + 1] + b, points[i + 1], points[i], za, za, cb, ca)
			Batch.quad_shaded(canvas, points[i], points[i + 1], points[i + 1] - b, points[i] - a, ca, cb, za, za)
		else:
			Batch.quad_shaded(canvas, points[i] + a, points[i + 1] + b, points[i + 1] - b, points[i] - a, ca, cb, cb, ca)


# --- fists -----------------------------------------------------------------------------------

## `p.x` fists thrown one after the other, each dragging a streak of itself.
func _fist(canvas: Node2D, part: Part, glow: bool) -> void:
	var size: Vector2 = part.extent()
	var count: int = 1 if few else int((part.spec["p"] as Vector4).x)
	var big: bool = size.y > 40.0
	for i: int in count:
		var lag: float = 0.22 * i
		var t: float = clampf((part.progress(now) - lag) / (1.0 - lag), 0.0, 1.0)
		if t <= 0.0 or t >= 1.0:
			continue
		var dir: Vector2 = part.facing()
		var lane: float = 0.0 if big else (_hash(part, i) - 0.5) * 58.0
		var tilt: float = -lane * 0.006 * signf(dir.x + 0.001)
		var xf := Transform2D(dir.angle() + tilt, part.anchor() + Vector2(0.0, lane))
		var push: float = 1.0 - pow(1.0 - minf(t / 0.45, 1.0), 3.0)
		var fade: float = (1.0 - smoothstep(0.5, 1.0, t)) * (1.0 if i == 0 else 0.7)
		var x: float = lerpf(4.0, size.x * (0.78 if big else 0.86), push)
		var r: float = size.y * 0.5 * (1.0 + (0.35 if big else 0.12) * (1.0 - push))
		var tail: float = maxf(x - size.x * (0.35 + 0.75 * (1.0 - t)), -10.0)
		var clear := Color(part.color_edge, 0.0)
		if glow:
			var hot := Color(part.color_edge, 0.42 * fade * strength)
			for s: float in [-1.0, 1.0]:
				Batch.quad_shaded(canvas, xf * Vector2(tail, 0.0), xf * Vector2(tail, s * r * 0.4), xf * Vector2(x, s * r * 1.7),
					xf * Vector2(x, 0.0), clear, clear, clear, hot)
				Batch.quad_shaded(canvas, xf * Vector2(x, 0.0), xf * Vector2(x, s * r * 1.7), xf * Vector2(x + r * 1.5, s * r * 0.7),
					xf * Vector2(x + r * 1.8, 0.0), hot, clear, clear, clear)
			continue
		for s: float in [-0.62, 0.0, 0.62]:
			var streak := Color(part.color_core if s == 0.0 else part.color_edge, 0.75 * fade)
			Batch.quad_shaded(canvas, xf * Vector2(tail + absf(s) * 14.0, s * r), xf * Vector2(x, s * r - r * 0.2), xf * Vector2(x, s * r + r * 0.2),
				xf * Vector2(tail + absf(s) * 14.0, s * r), clear, streak, streak, clear)
		_draw_fist(canvas, xf, x, r, part, fade)


## A closed hand seen from the side: four stacked fingers, a thumb laid across them and a wrist
## that dissolves into the streak.
static func _draw_fist(canvas: Node2D, xf: Transform2D, x: float, r: float, part: Part, fade: float) -> void:
	var ink := Color(VoidTokens.OUTLINE, 0.9 * fade)
	var hide := Color(part.color_edge, fade)
	var light := Color(part.color_edge.lerp(part.color_core, 0.55), fade)
	var rim: float = maxf(r * 0.11, 1.2)
	var gone := Color(part.color_edge, 0.0)
	Batch.quad_shaded(canvas, xf * Vector2(x - r * 2.3, -r * 0.35), xf * Vector2(x - r * 0.5, -r * 0.62), xf * Vector2(x - r * 0.5, r * 0.62),
		xf * Vector2(x - r * 2.3, r * 0.35), gone, hide, hide, gone)
	Batch.disc(canvas, xf * Vector2(x - r * 0.35, 0.0), r * 0.88 + rim, ink)
	Batch.disc(canvas, xf * Vector2(x - r * 0.35, 0.0), r * 0.88, hide)
	for k: int in 4:
		var y: float = (k - 1.5) * r * 0.45
		var tip: float = x + r * (0.52 if k == 1 or k == 2 else 0.40)
		_capsule(canvas, xf, Vector2(x - r * 0.2, y), Vector2(tip, y), r * 0.22 + rim, ink)
		_capsule(canvas, xf, Vector2(x - r * 0.2, y), Vector2(tip, y), r * 0.22, light)
	_capsule(canvas, xf, Vector2(x - r * 0.75, r * 0.62), Vector2(x + r * 0.22, r * 0.34), r * 0.24 + rim, ink)
	_capsule(canvas, xf, Vector2(x - r * 0.75, r * 0.62), Vector2(x + r * 0.22, r * 0.34), r * 0.24, hide.lightened(0.25))


static func _capsule(canvas: Node2D, xf: Transform2D, a: Vector2, b: Vector2, r: float, color: Color) -> void:
	var n: Vector2 = (b - a).normalized().orthogonal() * r
	_quad(canvas, xf, a + n, b + n, b - n, a - n, color)
	Batch.disc(canvas, xf * a, r, color)
	Batch.disc(canvas, xf * b, r, color)


# --- debris ----------------------------------------------------------------------------------

## Stones thrown up where the ground breaks: along the aim (p.y 0) or around a circle (p.y 1).
func _rocks(canvas: Node2D, part: Part, glow: bool) -> void:
	if glow:
		return
	var p: Vector4 = part.spec["p"]
	var reach: float = part.spec.get("scatter", maxf(part.reach, 60.0))
	var count: int = int(p.x) if not few else int(p.x * 0.5)
	var time: float = part.clock(now)
	var fade: float = 1.0 - smoothstep(0.72, 1.0, part.progress(now))
	for i: int in count:
		var h: float = _hash(part, i)
		var along: float = (float(i) + h) / float(count)
		var out: Vector2
		var origin: Vector2
		if p.y > 0.5:
			out = Vector2.from_angle(along * TAU)
			origin = part.ground + out * reach * (0.55 + 0.42 * _hash(part, i + 40))
		else:
			out = part.facing().orthogonal() * (1.0 if i % 2 == 0 else -1.0)
			origin = part.ground + part.facing() * reach * (0.08 + 0.9 * along) + out * 7.0
		var age: float = time - (0.0 if p.y > 0.5 else along * 0.10)
		if age <= 0.0:
			continue
		var speed := Vector2(out.x * (30.0 + 80.0 * h), -150.0 - 190.0 * _hash(part, i + 80))
		var lies: float = 2.0 * -speed.y / _GRAVITY
		var air: float = minf(age, lies)
		var at := origin + Vector2(speed.x * air, out.y * 12.0 * air / lies + speed.y * air + 0.5 * _GRAVITY * air * air)
		var r: float = 3.2 + 6.0 * _hash(part, i + 120) * _hash(part, i + 160)
		var turn: float = h * TAU + air * (h - 0.5) * 22.0
		if age < lies:
			Batch.ellipse(canvas, origin + Vector2(speed.x * air, 0.0), r, r * 0.4, Color(0.0, 0.0, 0.0, 0.28 * fade))
		_stone(canvas, at, turn, r + 1.6, r + 1.6, Color(VoidTokens.OUTLINE, 0.9 * fade))
		_stone(canvas, at, turn, r, r, Color(part.color_core.darkened(0.25 * h), fade))
		var hot: float = 1.0 - smoothstep(0.1, 0.5, age)
		_stone(canvas, at - Vector2(0.0, r * 0.25), turn, r * 0.6, r * 0.5, Color(part.color_core.lightened(0.35).lerp(part.color_edge, hot), fade))


static func _stone(canvas: Node2D, at: Vector2, turn: float, rx: float, ry: float, color: Color) -> void:
	var xf := Transform2D(turn, at)
	_quad(canvas, xf, Vector2(-rx, -ry * 0.35), Vector2(rx * 0.2, -ry), Vector2(rx, ry * 0.2), Vector2(-rx * 0.35, ry * 0.9), color)


## p.x sparks. p.y 0: rising from the feet; 1: sprayed from the centre; 2: rising without end.
func _embers(canvas: Node2D, part: Part, glow: bool) -> void:
	var p: Vector4 = part.spec["p"]
	var size: Vector2 = part.extent()
	var time: float = part.clock(now)
	var t: float = part.progress(now)
	var count: int = int(p.x) if not few else int(p.x * 0.5)
	for i: int in count:
		var h: float = _hash(part, i)
		var h2: float = _hash(part, i + 50)
		var life: float
		var at: Vector2
		var trail: Vector2
		if p.y == 1.0:
			life = t
			var dir := Vector2.from_angle(part.angle + (h - 0.5) * 2.6)
			var far: float = 1.0 - pow(1.0 - t, 2.5)
			at = part.anchor() + dir * size.x * (0.15 + (0.4 + 0.75 * h2) * far) + Vector2(0.0, 40.0 * t * t)
			trail = dir * -14.0 * (1.0 - t)
		else:
			life = fposmod(time * (0.9 + 0.5 * h2) + h, 1.0) if p.y == 2.0 else clampf(t * 1.5 - h * 0.5, 0.0, 1.0)
			at = part.anchor() + Vector2((h2 - 0.5) * size.x + sin(time * 5.0 + h * TAU) * 5.0, -size.y * (0.04 + life * (0.5 + 0.5 * h)))
			trail = Vector2(0.0, 9.0 * (1.0 - life))
		if life <= 0.0 or life >= 1.0:
			continue
		var bright: float = sin(PI * sqrt(life)) * (1.0 if not part.aura else 1.0 - smoothstep(0.95, 1.0, t))
		var r: float = 1.3 + 1.5 * h
		if glow:
			Batch.disc(canvas, at, r * 3.0, Color(part.color_edge, 0.22 * bright * strength))
			continue
		var wide: Vector2 = trail.orthogonal().normalized() * r
		var tip := Color(part.color_core, bright)
		var clear := Color(part.color_edge, 0.0)
		Batch.quad_shaded(canvas, at + wide, at + trail * 1.6, at + trail * 1.6, at - wide, tip, clear, clear, tip)
		Batch.disc(canvas, at, r, tip)
