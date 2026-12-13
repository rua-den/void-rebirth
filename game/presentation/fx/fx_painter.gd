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


static func paint(canvas: CanvasItem, e: FxEffect, glow: bool, reduced: bool, font: Font) -> void:
	match e.kind:
		FxEffect.Kind.SLASH:
			_slash(canvas, e, glow, reduced)
		FxEffect.Kind.CLAW:
			_claw(canvas, e, glow)
		FxEffect.Kind.SPARK:
			if glow:
				_spark(canvas, e, reduced)
		FxEffect.Kind.HIT_FLASH:
			if glow:
				_hit_flash(canvas, e)
		FxEffect.Kind.CAST:
			if glow:
				_cast(canvas, e)
		FxEffect.Kind.BOLT:
			_bolt(canvas, e, glow)
		FxEffect.Kind.ARCANE_IMPACT:
			if glow:
				_arcane(canvas, e, reduced)
		FxEffect.Kind.DEATH_BURST:
			_death(canvas, e, glow, reduced)
		FxEffect.Kind.NUMBER:
			if not glow:
				_number(canvas, e, font)
		FxEffect.Kind.TEXT:
			if not glow:
				_text(canvas, e, font)
		FxEffect.Kind.LEVEL_RING:
			_level(canvas, e, glow, font)
		FxEffect.Kind.ENRAGE_WAVE:
			_enrage(canvas, e, glow, reduced, font)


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


static func _diamond(canvas: CanvasItem, center: Vector2, angle: float, length: float, width: float, color: Color) -> void:
	var d: Vector2 = Vector2.from_angle(angle)
	var n: Vector2 = d.orthogonal()
	canvas.draw_colored_polygon(PackedVector2Array([center + d * length, center + n * width, center - d * length * 0.55, center - n * width]), color)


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
		canvas.draw_polygon(quad, PackedColorArray([c0, c1, c1, c0]))


# --- melee -----------------------------------------------------------------------------------

static func _slash(canvas: CanvasItem, e: FxEffect, glow: bool, reduced: bool) -> void:
	var p: float = e.progress()
	var to_target: Vector2 = e.to - e.pos
	var dist: float = to_target.length()
	var dir: Vector2 = Vector2.RIGHT if dist < 0.001 else to_target / dist
	var swing: float = 1.0 if e.variant % 2 == 0 else -1.0
	var span: float = deg_to_rad(150.0)
	var base: float = dir.angle() - swing * span * 0.5
	var head_t: float = ease_out(minf(1.0, p / 0.5))
	var head: float = base + swing * span * head_t
	var tail: float = lerpf(base, head, ease_in(clampf((p - 0.12) / 0.88, 0.0, 1.0)))
	var alpha: float = fade_out(p, 0.5)
	if alpha <= 0.0 or absf(head - tail) < 0.02:
		return
	var radius: float = clampf(dist * 0.85, 52.0, 88.0) * e.size
	var center: Vector2 = e.pos - dir * 8.0
	var steps: int = 14
	if glow:
		_arc_strip(canvas, center, radius, tail, head, 40.0 * e.size, with_alpha(VoidTokens.GOLD_DEEP, 0.0), with_alpha(VoidTokens.GOLD, 0.55 * alpha), steps)
		return
	_arc_strip(canvas, center, radius, tail, head, 18.0 * e.size, with_alpha(VoidTokens.GOLD, 0.0), with_alpha(VoidTokens.GOLD_BRIGHT, alpha), steps)
	_arc_strip(canvas, center, radius + 3.0, lerpf(tail, head, 0.45), head, 7.0 * e.size, with_alpha(VoidTokens.INK, 0.0), with_alpha(VoidTokens.INK, alpha * (0.7 if reduced else 1.0)), steps)
	var pts := PackedVector2Array()
	var cols := PackedColorArray()
	for i: int in 9:
		var f: float = float(i) / 8.0
		pts.append(center + Vector2.from_angle(lerpf(tail, head, f)) * (radius + 9.0 * e.size * f))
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
	var p: float = e.progress()
	var a: float = fade_out(p, 0.25)
	if a <= 0.0:
		return
	var axis: Vector2 = e.to - e.pos
	var length: float = axis.length()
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


static func _arcane(canvas: CanvasItem, e: FxEffect, reduced: bool) -> void:
	var p: float = e.progress()
	var a: float = fade_out(p, 0.25)
	var grow: float = ease_out(p)
	canvas.draw_circle(e.pos, (12.0 + 18.0 * p) * e.size, with_alpha(VoidTokens.MAGE_GLOW, 0.55 * pow(1.0 - p, 2.0)), true, -1.0, true)
	canvas.draw_arc(e.pos, (6.0 + 32.0 * grow) * e.size, 0.0, TAU, 40, with_alpha(VoidTokens.MAGE_ACCENT, a), 1.5 + 3.5 * (1.0 - p), true)
	var inner: float = clampf((p - 0.12) / 0.88, 0.0, 1.0)
	if inner > 0.0:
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
	if glow:
		var burst_t: float = minf(1.0, p * 3.2)
		canvas.draw_circle(e.pos, (6.0 + 20.0 * ease_out(burst_t)) * e.size, with_alpha(e.accent, 0.6 * (1.0 - burst_t)), true, -1.0, true)
		_ellipse_arc(canvas, e.pos + Vector2(0.0, 26.0 * e.size), (14.0 + 58.0 * ease_out(p)) * e.size, 0.42, with_alpha(e.color, a * 0.85), 2.0 + 4.0 * (1.0 - p))
		var count: int = 10 if reduced else 20
		if e.size > 1.4:
			count += 8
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
	for i: int in 3:
		var drift: Vector2 = Vector2((hash01(e.seed_value, i + 120) - 0.5) * 26.0, -34.0 * ease_out(p))
		var puff: float = (6.0 + 12.0 * p) * e.size
		canvas.draw_circle(e.pos + drift, puff, with_alpha(VoidTokens.ENEMY_BODY, 0.45 * (1.0 - p)), true, -1.0, true)


# --- text ------------------------------------------------------------------------------------

static func _centered(canvas: CanvasItem, font: Font, at: Vector2, text: String, size: int, color: Color, scale: float) -> void:
	if font == null:
		return
	canvas.draw_set_transform(at, 0.0, Vector2(scale, scale))
	canvas.draw_string_outline(font, Vector2(-180.0, 0.0), text, HORIZONTAL_ALIGNMENT_CENTER, 360.0, size, 6, with_alpha(VoidTokens.OUTLINE, color.a))
	canvas.draw_string(font, Vector2(-180.0, 0.0), text, HORIZONTAL_ALIGNMENT_CENTER, 360.0, size, color)
	canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


static func _number(canvas: CanvasItem, e: FxEffect, font: Font) -> void:
	var p: float = e.progress()
	var life: float = p * e.ttl
	var rise: float = 52.0 * ease_out(minf(1.0, life / 0.45))
	var drift: float = (hash01(e.seed_value, 1) - 0.5) * 30.0 * ease_out(p)
	var pop: float = 1.0 + 0.4 * (1.0 - ease_out(minf(1.0, life / 0.12)))
	var at: Vector2 = e.pos + Vector2(drift, -rise - float(e.variant) * 17.0)
	_centered(canvas, font, at, e.text, FONT_NUMBER, with_alpha(e.color, fade_out(p, 0.55)), pop * e.size)


static func _text(canvas: CanvasItem, e: FxEffect, font: Font) -> void:
	var p: float = e.progress()
	var rise: float = 26.0 * ease_out(p)
	var pop: float = 1.0 + 0.25 * (1.0 - ease_out(minf(1.0, p * e.ttl / 0.14)))
	var at: Vector2 = e.pos + Vector2(0.0, -rise)
	var color: Color = with_alpha(e.color, fade_out(p, 0.7) * minf(1.0, p * 14.0 + 0.2))
	_centered(canvas, font, at, e.text, FONT_TEXT, color, pop)
	if e.variant == 1 and font != null:
		# Loot gem marker left of the label (a small faceted diamond).
		var half: float = font.get_string_size(e.text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, FONT_TEXT).x * 0.5 * pop
		_diamond(canvas, at + Vector2(-half - 14.0, -7.0), 0.0, 7.0, 5.0, with_alpha(e.accent, color.a))
		_diamond(canvas, at + Vector2(-half - 14.0, -7.0), 0.0, 3.0, 2.0, with_alpha(VoidTokens.INK, color.a))


# --- milestones ------------------------------------------------------------------------------

static func _level(canvas: CanvasItem, e: FxEffect, glow: bool, font: Font) -> void:
	var p: float = e.progress()
	var a: float = fade_out(p, 0.55)
	if glow:
		var beam_h: float = 150.0 * ease_out(minf(1.0, p * 3.0))
		var half_w: float = 22.0 * (1.0 - 0.6 * p)
		var bottom: Color = with_alpha(VoidTokens.GOLD_BRIGHT, 0.3 * a)
		var top: Color = with_alpha(VoidTokens.GOLD, 0.0)
		canvas.draw_polygon(PackedVector2Array([e.pos + Vector2(-half_w, 0.0), e.pos + Vector2(half_w, 0.0), e.pos + Vector2(half_w * 0.5, -beam_h), e.pos + Vector2(-half_w * 0.5, -beam_h)]), PackedColorArray([bottom, bottom, top, top]))
		_ellipse_disc(canvas, e.pos, 38.0 * (1.0 - 0.3 * p), 0.4, with_alpha(VoidTokens.GOLD, 0.35 * a))
		_ellipse_arc(canvas, e.pos, 18.0 + 92.0 * ease_out(p), 0.42, with_alpha(VoidTokens.GOLD_BRIGHT, a), 2.0 + 5.0 * (1.0 - p))
		var second: float = clampf((p - 0.18) / 0.82, 0.0, 1.0)
		if second > 0.0:
			_ellipse_arc(canvas, e.pos, 14.0 + 62.0 * ease_out(second), 0.42, with_alpha(VoidTokens.INK, a * 0.8), 1.5 + 2.0 * (1.0 - second))
		return
	for i: int in 3:
		var f: float = fposmod(p * 1.4 + float(i) / 3.0, 1.0)
		var cx: float = float(i - 1) * 24.0
		var cy: float = -18.0 - 110.0 * f
		var ca: float = a * sin(PI * f)
		var col: Color = with_alpha(VoidTokens.GOLD_BRIGHT, ca)
		canvas.draw_polyline(PackedVector2Array([e.pos + Vector2(cx - 9.0, cy + 6.0), e.pos + Vector2(cx, cy - 4.0), e.pos + Vector2(cx + 9.0, cy + 6.0)]), col, 3.0, true)
	var title_rise: float = 12.0 * ease_out(p)
	var pop: float = 1.0 + 0.35 * (1.0 - ease_out(minf(1.0, p * e.ttl / 0.16)))
	_centered(canvas, font, e.pos + Vector2(0.0, -215.0 - title_rise), e.text, FONT_BANNER, with_alpha(VoidTokens.GOLD_BRIGHT, a), pop)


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
