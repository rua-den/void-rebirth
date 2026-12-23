class_name FxPainter
extends RefCounted
## Stateless drawing for FxEffect records. Two passes: `glow` (additive canvas: light, sparks,
## rings) and shape (normal blend: smoke, text, solid trails). Everything is a pure function of
## the effect record and its age, so a paused layer redraws identically and 1x/4x look alike.
## Colours come from VoidTokens only. Per-particle randomness is a hash of the effect seed.

const FONT_NUMBER: int = 24
const FONT_TEXT: int = 20
const FONT_BANNER: int = 28
const _CHEST: float = 42.0
const DEFAULT_TOP: float = 150.0
## FxEffect.variant of a BOLT released by an enemy.
const ENEMY_SHOT: int = 2


## Returns whether this canvas pass dispatched the effect to its painter.
static func paint(canvas: CanvasItem, e: FxEffect, glow: bool, reduced: bool, font: Font) -> bool:
	if e.age < 0.0 or e.ttl <= 0.0 or e.age >= e.ttl:
		return false
	if e.raster != null:
		if glow:
			return false
		_raster(canvas, e, reduced)
		return true
	match e.kind:
		FxEffect.Kind.SLASH:
			_slash(canvas, e, glow, reduced)
		FxEffect.Kind.CLAW:
			_claw(canvas, e, glow)
		FxEffect.Kind.SPARK when glow:
			_spark(canvas, e, reduced)
		FxEffect.Kind.HIT_FLASH when glow:
			_hit_flash(canvas, e)
		FxEffect.Kind.CAST when glow:
			_cast(canvas, e)
		FxEffect.Kind.BOLT:
			_bolt(canvas, e, glow)
		FxEffect.Kind.ARCANE_IMPACT when glow:
			_arcane(canvas, e, reduced)
		FxEffect.Kind.DEATH_BURST:
			_death(canvas, e, glow, reduced)
		FxEffect.Kind.NUMBER when not glow:
			_number(canvas, e, font)
		FxEffect.Kind.TEXT when not glow:
			_text(canvas, e, font)
		FxEffect.Kind.LEVEL_RING:
			_level(canvas, e, glow, font)
		FxEffect.Kind.ENRAGE_WAVE:
			_enrage(canvas, e, glow, reduced, font)
		_:
			return false
	return true


## Use the same shape pass, pool slot and resolved anchor as the paired procedural cue.
static func _raster(canvas: CanvasItem, e: FxEffect, reduced: bool) -> void:
	var cue := e.raster
	var at := e.to if e.kind == FxEffect.Kind.SLASH else e.pos
	var forward := e.raster_forward
	var clock := e.progress() * cue.duration
	if e.flight_launch_tick >= 0:
		at = e.to
		clock = fposmod(e.age, cue.duration)
		var segment := e.flight_current - e.flight_previous if e.flight_guided else e.to - e.pos
		if segment.length_squared() > 0.00001:
			forward = segment.normalized()
	canvas.draw_set_transform(at, forward.angle(), Vector2.ONE * cue.scale)
	var source := cue.frame_region(clock)
	canvas.draw_texture_rect_region(cue.atlas, Rect2(-cue.pivot, source.size), source, raster_tint(reduced), false, true)
	canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## The current setting applies even to a cue already playing. In reduced mode the
## raster uses less contrast without moving its registered apex or adding a glow pass.
static func raster_tint(reduced: bool) -> Color:
	return Color(1.0, 1.0, 1.0, 0.72) if reduced else Color.WHITE


# --- helpers ---------------------------------------------------------------------------------

static func hash01(seed_value: int, index: int) -> float:
	var x: int = (seed_value * 73856093) ^ (index * 19349663) ^ 0x5bd1e995
	x = (x ^ (x >> 13)) * 1274126177
	x = x ^ (x >> 16)
	return float(x & 0xffff) / 65535.0


static func ease_out(t: float) -> float:
	var u: float = 1.0 - clampf(t, 0.0, 1.0)
	return 1.0 - u * u * u


static func ease_in(t: float) -> float:
	var u: float = clampf(t, 0.0, 1.0)
	return u * u


static func with_alpha(c: Color, alpha: float) -> Color:
	return Color(c.r, c.g, c.b, c.a * clampf(alpha, 0.0, 1.0))


static func fade_out(p: float, start: float) -> float:
	return 1.0 - smoothstep(start, 1.0, p)


## Tiny, non-finite or collapsed particles have no visible footprint and must
## never reach the renderer's triangulator (owner Windows death-burst log).
static func diamond_vertices(center: Vector2, angle: float, length: float, width: float) -> PackedVector2Array:
	if not center.is_finite() or not is_finite(angle) or not is_finite(length) or not is_finite(width) or length < 0.25 or width < 0.25:
		return PackedVector2Array()
	var d: Vector2 = Vector2.from_angle(angle)
	var n: Vector2 = d.orthogonal()
	var points := PackedVector2Array([center + d * length, center + n * width, center - d * length * 0.55, center - n * width])
	for point: Vector2 in points:
		if not point.is_finite():
			return PackedVector2Array()
	if absf((points[1] - points[0]).cross(points[2] - points[0])) < 0.0001 or absf((points[2] - points[0]).cross(points[3] - points[0])) < 0.0001:
		return PackedVector2Array()
	return points


static func _diamond(canvas: CanvasItem, center: Vector2, angle: float, length: float, width: float, color: Color) -> void:
	if color.a <= 0.003:
		return
	var points := diamond_vertices(center, angle, length, width)
	if not points.is_empty():
		canvas.draw_colored_polygon(points, color)


static func _ellipse_arc(canvas: CanvasItem, center: Vector2, radius: float, squash: float, color: Color, width: float) -> void:
	canvas.draw_set_transform(center, 0.0, Vector2(1.0, squash))
	canvas.draw_arc(Vector2.ZERO, radius, 0.0, TAU, 56, color, width, true)
	canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


static func _ellipse_disc(canvas: CanvasItem, center: Vector2, radius: float, squash: float, color: Color) -> void:
	canvas.draw_set_transform(center, 0.0, Vector2(1.0, squash))
	canvas.draw_circle(Vector2.ZERO, radius, color, true, -1.0, true)
	canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## Tapered crescent: width 0 at the tail growing to `max_width` at the head, alpha likewise.
static func _arc_strip(canvas: CanvasItem, center: Vector2, radius: float, tail: float, head: float, max_width: float, tail_color: Color, head_color: Color, steps: int) -> void:
	for i: int in steps:
		var f0: float = float(i) / float(steps)
		var f1: float = float(i + 1) / float(steps)
		var a0: float = lerpf(tail, head, f0)
		var a1: float = lerpf(tail, head, f1)
		var w0: float = max_width * pow(f0, 1.25) * 0.5
		var w1: float = max_width * pow(f1, 1.25) * 0.5
		var d0: Vector2 = Vector2.from_angle(a0)
		var d1: Vector2 = Vector2.from_angle(a1)
		var quad := PackedVector2Array([center + d0 * (radius + w0), center + d1 * (radius + w1), center + d1 * (radius - w1), center + d0 * (radius - w0)])
		var c0: Color = tail_color.lerp(head_color, f0)
		var c1: Color = tail_color.lerp(head_color, f1)
		# At the tapered tail w0 is exactly zero: the first wedge is a
		# triangle, not a quad with duplicated first/last vertices.
		if i == 0:
			canvas.draw_polygon(PackedVector2Array([quad[0], quad[1], quad[2]]), PackedColorArray([c0, c1, c1]))
		else:
			canvas.draw_polygon(quad, PackedColorArray([c0, c1, c1, c0]))


# --- melee -----------------------------------------------------------------------------------

## Arc radius and centre of a slash: the arc's apex (angle = attacker-to-target direction) is `e.to`.
static func slash_radius(e: FxEffect) -> float:
	return clampf((e.to - e.pos).length() * 0.7, 50.0, 76.0) * e.size


static func slash_center(e: FxEffect) -> Vector2:
	var axis: Vector2 = e.to - e.pos
	var dir: Vector2 = Vector2.RIGHT if axis.length() < 0.001 else axis.normalized()
	return e.to - dir * slash_radius(e)


## Crescent that sweeps THROUGH the target: its apex sits on the target chest and its horns curve
## back toward the attacker, so the cut reads on the enemy and follows the swing direction.
static func _slash(canvas: CanvasItem, e: FxEffect, glow: bool, reduced: bool) -> void:
	var p: float = e.progress()
	var to_target: Vector2 = e.to - e.pos
	var dist: float = to_target.length()
	var dir: Vector2 = Vector2.RIGHT if dist < 0.001 else to_target / dist
	var swing: float = 1.0 if e.variant % 2 == 0 else -1.0
	var span: float = deg_to_rad(125.0)
	var base: float = dir.angle() - swing * span * 0.5
	var head_t: float = ease_out(minf(1.0, p / 0.45))
	var head: float = base + swing * span * head_t
	var tail: float = lerpf(base, head, ease_in(clampf((p - 0.1) / 0.9, 0.0, 1.0)))
	var alpha: float = fade_out(p, 0.5)
	if alpha <= 0.0 or absf(head - tail) < 0.02:
		return
	var radius: float = slash_radius(e)
	var center: Vector2 = slash_center(e)
	var steps: int = 8 if reduced else 14
	if glow:
		_arc_strip(canvas, center, radius, tail, head, 38.0 * e.size, with_alpha(VoidTokens.GOLD_DEEP, 0.0), with_alpha(VoidTokens.GOLD, 0.6 * alpha), steps)
		return
	_arc_strip(canvas, center, radius, tail, head, 16.0 * e.size, with_alpha(VoidTokens.GOLD, 0.0), with_alpha(VoidTokens.GOLD_BRIGHT, alpha), steps)
	_arc_strip(canvas, center, radius + 3.0, lerpf(tail, head, 0.45), head, 6.0 * e.size, with_alpha(VoidTokens.INK, 0.0), with_alpha(VoidTokens.INK, alpha * (0.7 if reduced else 1.0)), steps)
	var pts := PackedVector2Array()
	var cols := PackedColorArray()
	for i: int in 9:
		var f: float = float(i) / 8.0
		pts.append(center + Vector2.from_angle(lerpf(tail, head, f)) * (radius + 8.0 * e.size * f))
		cols.append(with_alpha(VoidTokens.INK, alpha * f))
	canvas.draw_polyline_colors(pts, cols, 2.0, true)


static func _claw(canvas: CanvasItem, e: FxEffect, glow: bool) -> void:
	var p: float = e.progress()
	var alpha: float = fade_out(p, 0.45)
	var reveal: float = ease_out(minf(1.0, p / 0.3))
	var color: Color = VoidTokens.ENEMY_EYE if glow else VoidTokens.INK
	for i: int in 3:
		var offset: Vector2 = Vector2(float(i - 1) * 11.0, float(i - 1) * 3.0)
		var a: Vector2 = e.pos + offset + Vector2(-16.0, -26.0) * e.size
		var b: Vector2 = e.pos + offset + Vector2(16.0, 26.0) * e.size
		var tip: Vector2 = a.lerp(b, reveal)
		var width: float = 7.0 if glow else 2.5
		canvas.draw_line(a, tip, with_alpha(color, alpha * (0.55 if glow else 1.0)), width, true)


static func _spark(canvas: CanvasItem, e: FxEffect, reduced: bool) -> void:
	var p: float = e.progress()
	var dir_angle: float = e.to.angle() if e.to.length() > 0.001 else 0.0
	var count: int = 6 if reduced else 9
	var alpha: float = fade_out(p, 0.3)
	for i: int in count:
		var spread: float = (hash01(e.seed_value, i) - 0.5) * deg_to_rad(150.0)
		var d: Vector2 = Vector2.from_angle(dir_angle + spread)
		var reach: float = (20.0 + hash01(e.seed_value, i + 31) * 30.0) * e.size
		var r1: float = 5.0 + reach * ease_out(p)
		var r0: float = r1 - reach * 0.55 * (1.0 - p)
		var col: Color = e.color if i % 3 != 0 else e.accent
		canvas.draw_line(e.pos + d * maxf(r0, 3.0), e.pos + d * r1, with_alpha(col, alpha), 2.6 - 1.4 * p, true)
	var core: float = 11.0 * e.size * (1.0 - ease_out(minf(1.0, p * 1.6)))
	if core > 0.5:
		_diamond(canvas, e.pos, 0.0, core, core * 0.45, with_alpha(e.accent, alpha))
		_diamond(canvas, e.pos, PI * 0.5, core * 0.8, core * 0.35, with_alpha(e.accent, alpha))


static func _hit_flash(canvas: CanvasItem, e: FxEffect) -> void:
	var p: float = e.progress()
	var a: float = e.intensity * (1.0 - p) * (1.0 - p)
	var r: float = 30.0 * e.size
	canvas.draw_circle(e.pos, r * 1.25, with_alpha(e.color, a * 0.18), true, -1.0, true)
	canvas.draw_circle(e.pos, r * 0.85, with_alpha(e.color, a * 0.32), true, -1.0, true)
	canvas.draw_circle(e.pos, r * 0.45, with_alpha(e.accent, a * 0.5), true, -1.0, true)


# --- arcane ----------------------------------------------------------------------------------

static func _cast(canvas: CanvasItem, e: FxEffect) -> void:
	var p: float = e.progress()
	var a: float = fade_out(p, 0.2)
	var r: float = lerpf(10.0, 30.0, ease_out(p)) * e.size
	canvas.draw_circle(e.pos, 16.0 * e.size, with_alpha(VoidTokens.MAGE_ACCENT, 0.32 * a * (1.0 - p)), true, -1.0, true)
	canvas.draw_arc(e.pos, r, 0.0, TAU, 32, with_alpha(VoidTokens.MAGE_GLOW, a), 2.5, true)
	for i: int in 4:
		var ang: float = p * 3.2 + float(i) * TAU * 0.25
		var d: Vector2 = Vector2.from_angle(ang)
		canvas.draw_line(e.pos + d * (r - 3.0), e.pos + d * (r + 7.0), with_alpha(VoidTokens.INK, a), 2.0, true)


static func _bolt(canvas: CanvasItem, e: FxEffect, glow: bool) -> void:
	if e.variant == ENEMY_SHOT:
		_glob(canvas, e, glow)
		return
	var p: float = e.progress()
	var a: float = 1.0 if e.flight_guided else fade_out(p, 0.25)
	if a <= 0.0:
		return
	var axis: Vector2 = e.to - e.pos
	var length: float = axis.length()
	if e.flight_guided:
		# At zero interpolation the segment can have zero drawn length.
		# The moving head remains visible at the observed position.
		var tint := with_alpha(VoidTokens.MAGE_GLOW, 0.4) if glow else VoidTokens.INK
		canvas.draw_circle(e.to, 9.0 if glow else 2.8, tint, true, -1.0, true)
	if length < 1.0:
		return
	var dir: Vector2 = axis / length
	var normal: Vector2 = dir.orthogonal()
	# Fully formed from frame one (an instant cast, not a travelling projectile); the crackle
	# re-seeds a few times so it reads as live energy.
	var crackle: int = e.seed_value + int(p * 4.0)
	var pts := PackedVector2Array()
	var steps: int = clampi(int(length / 18.0), 5, 14)
	for i: int in steps + 1:
		var f: float = float(i) / float(steps)
		var envelope: float = sin(PI * f) * 11.0 * (1.0 - 0.6 * p)
		var jitter: float = (hash01(crackle, i) - 0.5) * 2.0 * envelope
		pts.append(e.pos + axis * f + normal * jitter)
	var squeeze: float = 1.0 - 0.55 * p
	if glow:
		canvas.draw_polyline(pts, with_alpha(VoidTokens.MAGE_ACCENT, 0.42 * a), 15.0 * squeeze, true)
		canvas.draw_polyline(pts, with_alpha(VoidTokens.MAGE_GLOW, 0.55 * a), 6.0 * squeeze, true)
		canvas.draw_circle(e.pos, 11.0 * squeeze, with_alpha(VoidTokens.MAGE_GLOW, 0.5 * a), true, -1.0, true)
		return
	canvas.draw_polyline(pts, with_alpha(VoidTokens.INK, a), 2.4 * squeeze, true)
	for i: int in 3:
		var f: float = (float(i) + 1.0) / 4.0
		var mote: Vector2 = e.pos + axis * f + normal * (hash01(crackle, 40 + i) - 0.5) * 16.0
		canvas.draw_circle(mote, 2.4, with_alpha(VoidTokens.MAGE_GLOW, a), true, -1.0, true)


## Hostile projectile: a round dark-rimmed bile glob with a tail of shrinking drops and a
## shadow below it. Its shape, not only its hue, separates it from every player shot.
static func _glob(canvas: CanvasItem, e: FxEffect, glow: bool) -> void:
	var head: Vector2 = e.to
	var dir: Vector2 = e.flight_origin.direction_to(e.flight_endpoint)
	if glow:
		canvas.draw_circle(head, 19.0, Color(0.55, 0.85, 0.1, 0.3), true, -1.0, true)
		return
	_ellipse_disc(canvas, head - e.flight_start_lift, 9.0, 0.45, Color(0.0, 0.0, 0.0, 0.45))
	for i: int in range(3, 0, -1):
		var at: Vector2 = head - dir * (9.0 + 9.0 * i)
		canvas.draw_circle(at, 6.5 - i * 1.4, Color(0.02, 0.05, 0.0, 0.9), true, -1.0, true)
		canvas.draw_circle(at, 5.0 - i * 1.4, Color(0.62, 0.88, 0.16), true, -1.0, true)
	canvas.draw_circle(head, 11.5, Color(0.02, 0.05, 0.0), true, -1.0, true)
	canvas.draw_circle(head, 8.8, Color(0.8, 1.0, 0.24), true, -1.0, true)
	canvas.draw_circle(head + Vector2(-2.6, -2.8), 3.2, Color(1.0, 1.0, 0.86), true, -1.0, true)


static func _arcane(canvas: CanvasItem, e: FxEffect, reduced: bool) -> void:
	var p: float = e.progress()
	var a: float = fade_out(p, 0.25)
	var grow: float = ease_out(p)
	canvas.draw_circle(e.pos, (12.0 + 18.0 * p) * e.size, with_alpha(VoidTokens.MAGE_GLOW, 0.55 * pow(1.0 - p, 2.0)), true, -1.0, true)
	canvas.draw_arc(e.pos, (6.0 + 32.0 * grow) * e.size, 0.0, TAU, 40, with_alpha(VoidTokens.MAGE_ACCENT, a), 1.5 + 3.5 * (1.0 - p), true)
	var inner: float = clampf((p - 0.12) / 0.88, 0.0, 1.0)
	if inner > 0.0 and not reduced:
		canvas.draw_arc(e.pos, (4.0 + 20.0 * ease_out(inner)) * e.size, 0.0, TAU, 32, with_alpha(VoidTokens.MAGE_GLOW, a * 0.8), 1.5, true)
	var rays: int = 4 if reduced else 6
	for i: int in rays:
		var ang: float = float(i) * TAU / float(rays) + e.seed_value % 7 * 0.2
		var d: Vector2 = Vector2.from_angle(ang)
		canvas.draw_line(e.pos + d * (8.0 + 12.0 * grow) * e.size, e.pos + d * (14.0 + 30.0 * grow) * e.size, with_alpha(VoidTokens.MAGE_GLOW, a), 2.2 * (1.0 - p) + 0.8, true)
	if not reduced:
		for i: int in 4:
			var ang: float = hash01(e.seed_value, i) * TAU
			var r: float = (10.0 + 36.0 * grow * (0.6 + hash01(e.seed_value, i + 9) * 0.6)) * e.size
			_diamond(canvas, e.pos + Vector2.from_angle(ang) * r, ang, 5.0 * (1.0 - p) * e.size + 1.0, 2.0 * (1.0 - p) + 0.6, with_alpha(VoidTokens.INK, a))


# --- death -----------------------------------------------------------------------------------

static func _death(canvas: CanvasItem, e: FxEffect, glow: bool, reduced: bool) -> void:
	var p: float = e.progress()
	var life: float = p * e.ttl
	var a: float = fade_out(p, 0.35)
	if a <= 0.003:
		return
	if glow:
		var burst_t: float = minf(1.0, p * 3.2)
		canvas.draw_circle(e.pos, (6.0 + 20.0 * ease_out(burst_t)) * e.size, with_alpha(e.accent, 0.6 * (1.0 - burst_t)), true, -1.0, true)
		_ellipse_arc(canvas, e.pos + Vector2(0.0, 26.0 * e.size), (14.0 + 58.0 * ease_out(p)) * e.size, 0.42, with_alpha(e.color, a * 0.85), 2.0 + 4.0 * (1.0 - p))
		var count: int = 6 if reduced else 20
		if e.size > 1.4:
			count += 4 if reduced else 8
		for i: int in count:
			var ang: float = hash01(e.seed_value, i) * TAU
			var speed: float = (70.0 + hash01(e.seed_value, i + 50) * 170.0) * e.size
			var travel: float = speed * (1.0 - exp(-life * 4.5)) / 4.5
			var at: Vector2 = e.pos + Vector2.from_angle(ang) * travel + Vector2(0.0, 150.0 * life * life)
			var shrink: float = pow(1.0 - p, 0.8)
			var palette: Array[Color] = [VoidTokens.ENEMY_EYE, VoidTokens.CRYSTAL_VIOLET, VoidTokens.LANTERN_AMBER, VoidTokens.DANGER]
			var col: Color = palette[i % 4] if e.variant == 0 else (e.color if i % 2 == 0 else e.accent)
			_diamond(canvas, at, ang, (5.0 + hash01(e.seed_value, i + 90) * 6.5) * shrink * e.size, (2.2 + hash01(e.seed_value, i + 70) * 2.4) * shrink, with_alpha(col, minf(1.0, a * 1.4)))
		return
	var smoke_count: int = 1 if reduced else 3
	for i: int in smoke_count:
		var drift: Vector2 = Vector2((hash01(e.seed_value, i + 120) - 0.5) * 26.0, -34.0 * ease_out(p))
		var puff: float = (6.0 + 12.0 * p) * e.size
		canvas.draw_circle(e.pos + drift, puff, with_alpha(VoidTokens.ENEMY_BODY, 0.45 * (1.0 - p)), true, -1.0, true)


# --- text ------------------------------------------------------------------------------------

static func _centered(canvas: CanvasItem, font: Font, at: Vector2, text: String, size: int, color: Color, scale: float, plate: float = 0.0) -> void:
	if font == null:
		return
	canvas.draw_set_transform(at, 0.0, Vector2(scale, scale))
	if plate > 0.0:
		# Dark pill behind the glyphs keeps light digits readable on pale hit glows and keeps
		# dark-red ones readable on the stone floor and the dark HUD edge.
		var w: float = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, size).x * 0.5 + 9.0
		var h: float = float(size)
		var rect := Rect2(-w, -h * 0.82, w * 2.0, h * 1.08)
		canvas.draw_rect(rect, Color(VoidTokens.OUTLINE.r, VoidTokens.OUTLINE.g, VoidTokens.OUTLINE.b, 0.55 * plate * color.a), true)
	canvas.draw_string_outline(font, Vector2(-180.0, 0.0), text, HORIZONTAL_ALIGNMENT_CENTER, 360.0, size, 6, with_alpha(VoidTokens.OUTLINE, color.a))
	canvas.draw_string(font, Vector2(-180.0, 0.0), text, HORIZONTAL_ALIGNMENT_CENTER, 360.0, size, color)
	canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## Where a floating number is drawn at its current age (lane offset in e.to, then the rise).
static func number_position(e: FxEffect) -> Vector2:
	var p: float = e.progress()
	var life: float = p * e.ttl
	var rise: float = 44.0 * ease_out(minf(1.0, life / 0.5))
	return e.pos + e.to + Vector2((hash01(e.seed_value, 1) - 0.5) * 8.0 * ease_out(p), -rise)


static func _number(canvas: CanvasItem, e: FxEffect, font: Font) -> void:
	var p: float = e.progress()
	var life: float = p * e.ttl
	var pop: float = 1.0 + 0.35 * (1.0 - ease_out(minf(1.0, life / 0.12)))
	var color: Color = e.color.lightened(0.18)
	_centered(canvas, font, number_position(e), e.text, FONT_NUMBER, with_alpha(color, fade_out(p, 0.6)), pop * e.size, 1.0)


static func _text(canvas: CanvasItem, e: FxEffect, font: Font) -> void:
	var p: float = e.progress()
	var rise: float = 26.0 * ease_out(p)
	var pop: float = 1.0 + 0.25 * (1.0 - ease_out(minf(1.0, p * e.ttl / 0.14)))
	var at: Vector2 = e.pos + Vector2(0.0, -rise)
	var color: Color = with_alpha(e.color, fade_out(p, 0.7) * minf(1.0, p * 14.0 + 0.2))
	_centered(canvas, font, at, e.text, FONT_TEXT, color, pop, 0.8)
	if e.variant == 1 and font != null:
		# Loot gem marker left of the label (a small faceted diamond).
		var half: float = font.get_string_size(e.text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, FONT_TEXT).x * 0.5 * pop
		_diamond(canvas, at + Vector2(-half - 14.0, -7.0), 0.0, 7.0, 5.0, with_alpha(e.accent, color.a))
		_diamond(canvas, at + Vector2(-half - 14.0, -7.0), 0.0, 3.0, 2.0, with_alpha(VoidTokens.INK, color.a))


# --- milestones ------------------------------------------------------------------------------

## Level-up: a clean expanding ground ring plus rising motes on both flanks. Nothing is filled or
## drawn down the middle, so the character sprite stays fully visible. `e.size` scales to the
## player's measured height.
static func _level(canvas: CanvasItem, e: FxEffect, glow: bool, font: Font) -> void:
	var p: float = e.progress()
	var a: float = fade_out(p, 0.55)
	var k: float = maxf(e.size, 0.5)
	if glow:
		_ellipse_arc(canvas, e.pos, (16.0 + 90.0 * ease_out(p)) * k, 0.38, with_alpha(VoidTokens.GOLD_BRIGHT, a), 2.0 + 4.0 * (1.0 - p))
		var second: float = clampf((p - 0.16) / 0.84, 0.0, 1.0)
		if second > 0.0:
			_ellipse_arc(canvas, e.pos, (12.0 + 56.0 * ease_out(second)) * k, 0.38, with_alpha(VoidTokens.GOLD, a * 0.6), 1.2 + 1.8 * (1.0 - second))
		var rise_t: float = clampf(p / 0.7, 0.0, 1.0)
		if rise_t < 1.0:
			# Thin hoop rising from the feet past the head: a line, never a fill.
			_ellipse_arc(canvas, e.pos + Vector2(0.0, -DEFAULT_TOP * 0.95 * k * ease_out(rise_t)), 30.0 * k, 0.3, with_alpha(VoidTokens.GOLD_BRIGHT, 0.75 * sin(PI * rise_t)), 2.0)
		for i: int in 14:
			var phase: float = hash01(e.seed_value + 3, i)
			var f: float = fposmod(p * 1.25 + phase, 1.0)
			var side: float = -1.0 if i % 2 == 0 else 1.0
			var cx: float = side * (24.0 + 24.0 * hash01(e.seed_value + 5, i + 20)) * k
			var cy: float = -(10.0 + 120.0 * ease_out(f)) * k
			var ca: float = a * sin(PI * f)
			_diamond(canvas, e.pos + Vector2(cx, cy), -PI * 0.5, (6.0 + 4.0 * hash01(e.seed_value, i)) * (1.0 - 0.4 * f), 2.3, with_alpha(VoidTokens.GOLD_BRIGHT, ca))
		return
	for i: int in 6:
		var phase: float = hash01(e.seed_value + 3, i * 2)
		var f: float = fposmod(p * 1.25 + phase, 1.0)
		var side: float = -1.0 if i % 2 == 0 else 1.0
		var cx: float = side * (24.0 + 24.0 * hash01(e.seed_value + 5, i * 2 + 20)) * k
		var cy: float = -(10.0 + 120.0 * ease_out(f)) * k
		canvas.draw_circle(e.pos + Vector2(cx, cy), 2.0, with_alpha(VoidTokens.INK, a * sin(PI * f)), true, -1.0, true)
	var title_rise: float = 12.0 * ease_out(p)
	var pop: float = 1.0 + 0.35 * (1.0 - ease_out(minf(1.0, p * e.ttl / 0.16)))
	_centered(canvas, font, e.pos + Vector2(0.0, -(DEFAULT_TOP + 45.0) * k - title_rise), e.text, FONT_BANNER, with_alpha(VoidTokens.GOLD_BRIGHT, a), pop, 0.8)


static func _enrage(canvas: CanvasItem, e: FxEffect, glow: bool, reduced: bool, font: Font) -> void:
	var p: float = e.progress()
	var a: float = fade_out(p, 0.4)
	if glow:
		var reach: float = 230.0 * e.size
		_ellipse_disc(canvas, e.pos, 60.0 * e.size * (1.0 - 0.5 * p), 0.42, with_alpha(VoidTokens.ENEMY_ENRAGED, 0.38 * a))
		_ellipse_arc(canvas, e.pos, 20.0 + reach * ease_out(p), 0.42, with_alpha(VoidTokens.ENEMY_ENRAGED, a), 3.0 + 11.0 * (1.0 - p))
		var second: float = clampf((p - 0.14) / 0.86, 0.0, 1.0)
		if second > 0.0:
			_ellipse_arc(canvas, e.pos, 14.0 + reach * 0.7 * ease_out(second), 0.42, with_alpha(VoidTokens.DANGER, a * 0.8), 2.0 + 5.0 * (1.0 - second))
		var rays: int = 8 if reduced else 14
		for i: int in rays:
			var ang: float = float(i) * TAU / float(rays) + hash01(e.seed_value, i) * 0.25
			var d: Vector2 = Vector2.from_angle(ang) * Vector2(1.0, 0.42)
			var r1: float = (30.0 + reach * 0.85 * ease_out(p))
			canvas.draw_line(e.pos + d * (r1 - 26.0), e.pos + d * r1, with_alpha(VoidTokens.LANTERN_AMBER, a), 2.5, true)
		return
	var rise: float = 14.0 * ease_out(p)
	var pop: float = 1.0 + 0.4 * (1.0 - ease_out(minf(1.0, p * e.ttl / 0.16)))
	_centered(canvas, font, e.pos + Vector2(0.0, -150.0 * e.size - rise), e.text, FONT_BANNER, with_alpha(VoidTokens.ENEMY_ENRAGED, a), pop)
