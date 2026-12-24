class_name FxBurst
extends RefCounted
## Burst primitives for the hit, kill, cast, level-up and drop cues. Stateless: every vertex is a
## function of one FxEffect record and its age, with per-particle variation hashed from the seed, so
## there is no particle storage, no RNG stream and a paused layer redraws identically. Shapes are
## EnemyShapeBatch primitives, which the Compatibility renderer merges into very few draw calls.
## `canvas` is duck-typed (draw_primitive only) so tests can record the geometry.
##
## Techniques (not code or assets) adapted from pixelfx, MIT; see PROVENANCE.md beside this file.

const Batch := preload("res://game/presentation/enemies/rig/enemy_shape_batch.gd")

## Height of a ground circle relative to its width.
const SQUASH: float = 0.42
const GRAVITY: float = 900.0
## A burst with intensity zero sits on a ground warning (volatile elite): everything it draws
## stays this far above the feet, with its cue centred no lower than ALOFT_HEIGHT.
const ALOFT_CLEARANCE: float = 10.0
const ALOFT_HEIGHT: float = 48.0
## Share of full strength that every flash and additive light keeps under reduced effects.
const REDUCED_LIGHT: float = 0.45


## Normal-blend pass: the crisp shapes, with dark edges so they read on a white hit flash.
static func shapes(canvas: Object, e: FxEffect, reduced: bool) -> void:
	if e.raster != null or not _live(e):
		return
	match e.kind:
		FxEffect.Kind.SPARK:
			_hit(canvas, e, reduced)
		FxEffect.Kind.DEATH_BURST:
			if e.intensity > 0.0:
				_death(canvas, e, reduced)
			else:
				_death_aloft(canvas, e, reduced)
		FxEffect.Kind.SKILL_CAST:
			_skill_cast(canvas, e, reduced)
		FxEffect.Kind.LEVEL_RING:
			_level_glints(canvas, e, reduced)
		FxEffect.Kind.TEXT when e.variant == 1:
			_loot_glints(canvas, e, reduced)


## Additive pass: soft light only.
static func glow(canvas: Object, e: FxEffect, reduced: bool) -> void:
	if e.raster != null or not _live(e):
		return
	var p: float = e.progress()
	var t: float = p * e.ttl
	var k: float = light(reduced)
	match e.kind:
		FxEffect.Kind.HIT_FLASH:
			# Its intensity is already set for the mode when the flash is spawned.
			var a: float = e.intensity * (1.0 - p) * (1.0 - p)
			_halo(canvas, e.pos, 40.0 * e.size, 40.0 * e.size, _a(e.color, a * 0.6))
			Batch.disc(canvas, e.pos, 13.0 * e.size, _a(e.accent, a * 0.45))
		FxEffect.Kind.SPARK:
			_halo(canvas, e.pos, 46.0 * e.size, 46.0 * e.size, _a(e.color, e.intensity * k * 0.7 * exp(-t / 0.07)))
		FxEffect.Kind.CAST:
			_cast(canvas, e, k)
		FxEffect.Kind.SKILL_CAST:
			var charge: float = sin(PI * p)
			var release: float = clampf((p - 0.5) * 2.0, 0.0, 1.0)
			_halo(canvas, e.pos + Vector2(0.0, e.floor_drop), 46.0, 46.0 * SQUASH, _a(e.color, k * 0.4 * charge))
			_halo(canvas, e.pos, 34.0, 34.0, _a(e.color, k * 0.5 * release * (1.0 - release) * 4.0))
		FxEffect.Kind.DEATH_BURST:
			_death_light(canvas, e, p, t, k)
		FxEffect.Kind.LEVEL_RING:
			_level_light(canvas, e, p, k)
		FxEffect.Kind.TEXT when e.variant == 1:
			var bloom: float = exp(-t / 0.22)
			_halo(canvas, label_position(e) + Vector2(0.0, -7.0), 110.0, 24.0, _a(e.accent, k * 0.55 * bloom))


## Strength factor for a flash or light under the current setting.
static func light(reduced: bool) -> float:
	return REDUCED_LIGHT if reduced else 1.0


## Where a reward label sits at its current age.
static func label_position(e: FxEffect) -> Vector2:
	return e.pos + Vector2(0.0, -26.0 * FxPainter.ease_out(e.progress()))


## Ballistic debris that lands on `floor_y`, hops once and rests. Returns (x, y, spin time).
static func shard_state(origin: Vector2, velocity: Vector2, floor_y: float, t: float) -> Vector3:
	var drop: float = maxf(floor_y - origin.y, 0.0)
	var land: float = (-velocity.y + sqrt(velocity.y * velocity.y + 2.0 * GRAVITY * drop)) / GRAVITY
	if t < land:
		return Vector3(origin.x + velocity.x * t, origin.y + velocity.y * t + 0.5 * GRAVITY * t * t, t)
	var hop: float = maxf(velocity.y + GRAVITY * land, 0.0) * 0.3
	var air: float = minf(t - land, 2.0 * hop / GRAVITY)
	var x: float = origin.x + velocity.x * land + velocity.x * 0.4 * air
	return Vector3(x, floor_y - hop * air + 0.5 * GRAVITY * air * air, land + air)


# --- hit ---------------------------------------------------------------------------------------

## Three flash beats (slam, reach, linger) on a lopsided cross whose long ray follows the blow,
## then speed-stretched sparks thrown along it and chips falling to the floor.
static func _hit(canvas: Object, e: FxEffect, reduced: bool) -> void:
	var p: float = e.progress()
	var t: float = p * e.ttl
	var aim: float = e.to.angle() if e.to.length_squared() > 0.000001 else 0.0
	var fade: float = FxPainter.fade_out(p, 0.45)
	var k: float = e.size * (0.9 if reduced else 1.0)
	var flash: float = light(reduced)
	for i: int in (7 if reduced else 11):
		var angle: float = aim + (FxPainter.hash01(e.seed_value, i) - 0.5) * 1.7
		var speed: float = (220.0 + FxPainter.hash01(e.seed_value, i + 17) * 260.0) * e.size
		var head: Vector2 = _thrown(e.pos, angle, speed, t)
		var tail: Vector2 = _thrown(e.pos, angle, speed, maxf(0.0, t - 0.035))
		_streak(canvas, tail, head, 4.2 * (1.0 - p) + 0.8, _a(e.color, 0.0), _a(e.color if i % 3 != 0 else e.accent, fade))
	for i: int in (3 if reduced else 5):
		var side: float = 1.0 if cos(aim) >= 0.0 else -1.0
		var velocity := Vector2(side * (40.0 + FxPainter.hash01(e.seed_value, i + 40) * 130.0),
			-60.0 - FxPainter.hash01(e.seed_value, i + 50) * 130.0)
		var state := shard_state(e.pos, velocity, e.pos.y + e.floor_drop, t)
		_diamond(canvas, Vector2(state.x, state.y), state.z * 14.0 + float(i), 4.6 * k, 2.4 * k, _a(e.color, fade))
	if e.intensity <= 0.0:
		return
	if t < 0.035:
		_cross(canvas, e.pos, aim, k, 1.0, 1.0, e.color, flash)
	elif t < 0.075:
		_cross(canvas, e.pos, aim, k, 1.22, 0.55, e.color, flash)
	elif t < 0.12:
		var dir := Vector2.from_angle(aim)
		_blade(canvas, e.pos + dir * 22.0 * k, aim, 40.0 * k, 2.2, _a(e.color, 0.9 * flash))
	var core: float = 9.0 * k * (1.0 - FxPainter.ease_in(clampf(t / 0.09, 0.0, 1.0)))
	if core > 0.5:
		Batch.disc(canvas, e.pos, core * 1.25, _a(e.color, 0.8))
		Batch.disc(canvas, e.pos, core * 0.8, VoidTokens.INK)
	# A heavy blow also cracks the air: two thin arcs opening across its path.
	if e.size > 1.2 and t < 0.2:
		var open: float = t / 0.2
		for side: float in [0.0, PI]:
			_arc(canvas, e.pos, (16.0 + 42.0 * FxPainter.ease_out(open)) * k, aim + side - 0.65 + 0.3 * open, aim + side + 0.65 - 0.3 * open,
				4.0 * (1.0 - open) + 0.8, _a(e.color.lightened(0.2), (1.0 - open) * flash), 7, 1.0)


static func _cross(canvas: Object, at: Vector2, aim: float, k: float, reach: float, weight: float, color: Color, alpha: float) -> void:
	# Ray angle offset, length and half width: long along the blow, a stub behind, unequal arms.
	for i: int in 4:
		var angle: float = aim + [0.0, PI, -PI * 0.5, PI * 0.5][i]
		var length: float = [66.0, 18.0, 27.0, 20.0][i] * k * reach
		var half: float = [4.0, 3.0, 2.8, 2.4][i] * k * weight
		_blade(canvas, at, angle, length, half + 2.4, _a(color, 0.45 * alpha))
		_blade(canvas, at, angle, length, half, _a(color.lightened(0.45), alpha))


# --- kill --------------------------------------------------------------------------------------

## A pop, a ground ring that breaks into arcs, the silhouette splintering into shards that settle,
## embers and, for an ordinary enemy, a wisp leaving the body. An elite (variant 2) adds its affix
## colour, a second ring and more debris.
static func _death(canvas: Object, e: FxEffect, reduced: bool) -> void:
	var p: float = e.progress()
	var t: float = p * e.ttl
	var fade: float = FxPainter.fade_out(p, 0.6)
	var elite: bool = e.variant == 2
	var floor_y: float = e.pos.y + e.floor_drop
	var ground := Vector2(e.pos.x, floor_y)
	var ring: Color = e.accent if elite else VoidTokens.ENEMY_EYE if e.variant == 0 else e.color
	_broken_ring(canvas, ground, t, (62.0 if elite else 50.0) * e.size, ring, e.seed_value, reduced)
	if elite:
		_broken_ring(canvas, ground, t - 0.11, 72.0, ring, e.seed_value + 7, reduced)

	var body: Color = e.color if e.variant == 1 else VoidTokens.ENEMY_BODY
	var edge: Color = e.color.lightened(0.35)
	var count: int = (9 if reduced else 16) + (6 if elite else 0) + (6 if e.size > 1.6 else 0)
	for i: int in count:
		var h: float = FxPainter.hash01(e.seed_value, i)
		var side: float = FxPainter.hash01(e.seed_value, i + 30) - 0.5
		var origin: Vector2 = e.pos + Vector2(side * 24.0, (FxPainter.hash01(e.seed_value, i + 60) - 0.55) * 34.0) * e.size
		var velocity := Vector2(side * 210.0 + e.to.x * (50.0 + h * 80.0), -50.0 - h * 230.0) * sqrt(e.size)
		var state := shard_state(origin, velocity, floor_y + (FxPainter.hash01(e.seed_value, i + 90) - 0.5) * 18.0, t)
		var at := Vector2(state.x, state.y)
		var angle: float = h * TAU + state.z * (side * 30.0)
		var long: float = (5.0 + FxPainter.hash01(e.seed_value, i + 120) * 6.0) * sqrt(e.size)
		var fill: Color = e.accent if elite and i % 3 == 0 else ring if i % 4 == 0 else body
		_diamond(canvas, at, angle, long + 2.0, long * 0.5 + 1.5, _a(edge if fill == body else VoidTokens.OUTLINE, fade))
		_diamond(canvas, at, angle, long, long * 0.5, _a(fill, fade))

	var ember: float = 1.0 - clampf(t / 0.36, 0.0, 1.0)
	for i: int in (6 if reduced else 12) + (4 if elite else 0):
		var angle: float = -PI * 0.5 + (FxPainter.hash01(e.seed_value, i + 150) - 0.5) * 3.6
		var speed: float = (130.0 + FxPainter.hash01(e.seed_value, i + 170) * 220.0) * e.size
		var head: Vector2 = _thrown(e.pos, angle, speed, t)
		var tail: Vector2 = _thrown(e.pos, angle, speed, maxf(0.0, t - 0.045))
		_streak(canvas, tail, head, 3.6 * ember + 0.6, _a(ring, 0.0), _a(ring.lightened(0.4), ember))

	if e.variant == 0 and t > 0.08:
		var rise: float = t - 0.08
		for i: int in 3:
			var lag: float = rise - float(i) * 0.06
			if lag > 0.0:
				var at: Vector2 = e.pos + Vector2(sin(lag * 11.0 + e.seed_value % 7) * 9.0, -14.0 - 85.0 * lag)
				_diamond(canvas, at, -PI * 0.5, 7.0 - i * 1.6, 4.0 - i * 0.9, _a(VoidTokens.ENEMY_EYE, fade * (1.0 - 0.28 * i)))
	if t < 0.06:
		_cross(canvas, e.pos, -0.3, 0.8 * e.size, 1.0 + t * 4.0, 1.0 - t * 8.0, VoidTokens.INK, light(reduced))


## Where the cue of a burst that keeps off the floor is centred: body height.
static func aloft_centre(e: FxEffect) -> Vector2:
	return Vector2(e.pos.x, minf(e.pos.y, e.pos.y + e.floor_drop - ALOFT_HEIGHT))


## The kill cue over a ground warning: no ring, no falling debris, no embers. A pop and a fan of
## affix shards thrown up and out, hanging at body height until they fade.
static func _death_aloft(canvas: Object, e: FxEffect, reduced: bool) -> void:
	var p: float = e.progress()
	var t: float = p * e.ttl
	var fade: float = FxPainter.fade_out(p, 0.6)
	var centre: Vector2 = aloft_centre(e)
	var lowest: float = e.pos.y + e.floor_drop - ALOFT_CLEARANCE
	var out: float = (1.0 - exp(-7.0 * t)) / 7.0
	for i: int in (10 if reduced else 16):
		var h: float = FxPainter.hash01(e.seed_value, i)
		var angle: float = -PI + PI * (float(i) + h) / (10.0 if reduced else 16.0)
		var long: float = (6.0 + FxPainter.hash01(e.seed_value, i + 120) * 6.0) * sqrt(e.size)
		var at: Vector2 = centre + Vector2.from_angle(angle) * (190.0 + h * 170.0) * e.size * out + Vector2(0.0, 26.0 * t)
		at.y = minf(at.y, lowest - long - 2.0)
		var fill: Color = e.accent if i % 3 != 0 else VoidTokens.ENEMY_BODY
		_diamond(canvas, at, angle, long + 2.0, long * 0.5 + 1.5, _a(VoidTokens.OUTLINE if i % 3 != 0 else e.accent, fade))
		_diamond(canvas, at, angle, long, long * 0.5, _a(fill, fade))
	if t < 0.06:
		var k: float = minf(0.8 * e.size, (lowest - centre.y) / 32.0)
		_cross(canvas, centre, -0.3, k, 1.0 + t * 4.0, 1.0 - t * 8.0, VoidTokens.INK, light(reduced))


static func _death_light(canvas: Object, e: FxEffect, p: float, t: float, k: float) -> void:
	if e.intensity <= 0.0:
		var centre: Vector2 = aloft_centre(e)
		var tall: float = minf(40.0 * e.size, e.pos.y + e.floor_drop - ALOFT_CLEARANCE - centre.y)
		_halo(canvas, centre, 40.0 * e.size, tall, _a(e.accent, k * 0.65 * exp(-t / 0.09)))
		return
	_halo(canvas, e.pos, 40.0 * e.size, 40.0 * e.size, _a(e.accent, k * 0.65 * exp(-t / 0.09)))
	if e.variant != 2:
		return
	var floor_at := e.pos + Vector2(0.0, e.floor_drop)
	var life: float = clampf(t / 0.45, 0.0, 1.0)
	_pillar(canvas, floor_at, 26.0 * (1.0 - 0.7 * life), 190.0 * FxPainter.ease_out(life), _a(e.accent, k * 0.75 * (1.0 - life)))
	_halo(canvas, floor_at, 85.0, 85.0 * SQUASH, _a(e.accent, k * 0.5 * (1.0 - p) * e.intensity))


static func _broken_ring(canvas: Object, at: Vector2, t: float, reach: float, color: Color, seed_value: int, reduced: bool) -> void:
	var u: float = t / 0.3
	if u < 0.0 or u >= 1.0:
		return
	var radius: float = 12.0 + reach * FxPainter.ease_out(u)
	var span: float = TAU / 5.0 * lerpf(0.85, 0.2, u)
	for i: int in 5:
		var from: float = float(i) * TAU / 5.0 + FxPainter.hash01(seed_value, i + 200) * 0.6
		_arc(canvas, at, radius, from, from + span, 5.0 * (1.0 - u) + 1.0, _a(color, 1.0 - u * u), 3 if reduced else 5)


# --- cast ----------------------------------------------------------------------------------------

## Projectile release: a short muzzle cross along the shot and a ring breaking outward.
static func _cast(canvas: Object, e: FxEffect, k: float) -> void:
	var p: float = e.progress()
	var a: float = FxPainter.fade_out(p, 0.3)
	var aim: float = e.to.angle() if e.to.length_squared() > 0.000001 else 0.0
	a *= k
	_halo(canvas, e.pos, 26.0, 26.0, _a(e.color.darkened(0.15), k * 0.55 * (1.0 - p)))
	_blade(canvas, e.pos, aim, 34.0 * (1.0 - 0.4 * p), 6.0 * (1.0 - p), _a(VoidTokens.INK, a))
	_blade(canvas, e.pos, aim + PI * 0.5, 17.0, 4.0 * (1.0 - p), _a(e.color, a))
	_blade(canvas, e.pos, aim - PI * 0.5, 17.0, 4.0 * (1.0 - p), _a(e.color, a))
	var radius: float = lerpf(9.0, 30.0, FxPainter.ease_out(p))
	for i: int in 4:
		var from: float = aim + float(i) * PI * 0.5 + 0.35
		_arc(canvas, e.pos, radius, from, from + 0.9, 3.0, _a(e.color, a), 4, 1.0)


## Active skill start: a ground sigil closing on the feet and energy drawn into the chest, then a
## glint as it lets go. It stays around the body so the silhouette and face remain readable.
static func _skill_cast(canvas: Object, e: FxEffect, reduced: bool) -> void:
	var p: float = e.progress()
	var a: float = FxPainter.fade_out(p, 0.7)
	var ground: Vector2 = e.pos + Vector2(0.0, e.floor_drop)
	var radius: float = lerpf(66.0, 30.0, FxPainter.ease_out(p))
	for i: int in 4:
		var from: float = float(i) * PI * 0.5 + p * 2.4
		_arc(canvas, ground, radius, from, from + 0.95, 4.5, _a(e.color, a), 4 if reduced else 7)
	for i: int in (8 if reduced else 14):
		var pull: float = clampf((p - FxPainter.hash01(e.seed_value, i) * 0.25) / 0.55, 0.0, 1.0)
		if pull <= 0.0 or pull >= 1.0:
			continue
		var angle: float = float(i) * 2.399 + FxPainter.hash01(e.seed_value, i + 9)
		var dir := Vector2.from_angle(angle)
		var far: float = 62.0 + FxPainter.hash01(e.seed_value, i + 19) * 26.0
		var head: float = lerpf(far, 14.0, FxPainter.ease_in(pull))
		_streak(canvas, e.pos + dir * (head + 22.0 * pull + 4.0), e.pos + dir * head, 4.0, _a(e.color, 0.0), _a(e.color.lightened(0.3), a))
	var release: float = clampf((p - 0.55) / 0.45, 0.0, 1.0)
	if release > 0.0 and release < 1.0:
		_star(canvas, e.pos + Vector2(0.0, -4.0), 23.0 * sin(PI * release), _a(VoidTokens.INK, 1.0 - release * 0.5))
		for side: float in [-1.0, 1.0]:
			var lift: float = 90.0 * FxPainter.ease_out(release)
			_streak(canvas, ground + Vector2(side * 30.0, -lift * 0.4), ground + Vector2(side * 30.0, -lift), 3.5, _a(e.color, 0.0), _a(e.color, 1.0 - release))


# --- milestones ----------------------------------------------------------------------------------

## Two thin light columns on the flanks; the middle stays clear so the character is never covered.
static func _level_light(canvas: Object, e: FxEffect, p: float, light_share: float) -> void:
	var k: float = maxf(e.size, 0.5)
	var rise: float = FxPainter.ease_out(clampf(p / 0.3, 0.0, 1.0))
	var a: float = light_share * 0.65 * FxPainter.fade_out(p, 0.3)
	for side: float in [-1.0, 1.0]:
		_pillar(canvas, e.pos + Vector2(side * 40.0 * k, 0.0), 12.0 * k, 185.0 * k * rise, _a(VoidTokens.GOLD_BRIGHT, a))
	_halo(canvas, e.pos, 80.0 * k, 80.0 * k * SQUASH, _a(VoidTokens.GOLD, light_share * 0.7 * FxPainter.fade_out(p, 0.0)))


static func _level_glints(canvas: Object, e: FxEffect, reduced: bool) -> void:
	var p: float = e.progress()
	var k: float = maxf(e.size, 0.5)
	for i: int in (7 if reduced else 12):
		var local: float = (p - FxPainter.hash01(e.seed_value + 11, i) * 0.55) / 0.3
		if local <= 0.0 or local >= 1.0:
			continue
		var side: float = -1.0 if i % 2 == 0 else 1.0
		var at := Vector2(side * (34.0 + 42.0 * FxPainter.hash01(e.seed_value + 11, i + 30)),
			-(20.0 + 140.0 * FxPainter.hash01(e.seed_value + 11, i + 60))) * k
		_star(canvas, e.pos + at, 13.0 * sin(PI * local) * k, VoidTokens.GOLD_BRIGHT)
	var burst: float = p * e.ttl
	if burst < 0.3:
		for i: int in 8:
			var angle: float = PI * (float(i) + 0.5) / 4.0
			var out := Vector2(cos(angle), sin(angle) * SQUASH)
			var head: float = 110.0 * k * FxPainter.ease_out(burst / 0.3)
			_streak(canvas, e.pos + out * head * 0.55, e.pos + out * head, 4.5, _a(VoidTokens.GOLD, 0.0), _a(VoidTokens.GOLD_BRIGHT, 1.0 - burst / 0.3))


## A drop: a flare line sweeping out under the label and glints popping around it.
static func _loot_glints(canvas: Object, e: FxEffect, reduced: bool) -> void:
	var t: float = e.progress() * e.ttl
	var at: Vector2 = label_position(e) + Vector2(0.0, -7.0)
	var half: float = 26.0 + e.text.length() * 5.4
	if t < 0.34:
		var u: float = t / 0.34
		var reach := Vector2((half + 60.0) * FxPainter.ease_out(u), 0.0)
		var thick := Vector2(0.0, 2.6 * (1.0 - u))
		var line: Vector2 = at + Vector2(0.0, -17.0)
		Batch.quad(canvas, line - reach, line - thick, line + reach, line + thick, _a(e.accent.lightened(0.45), 1.0 - u * u))
	for i: int in (5 if reduced else 8):
		var local: float = (t - float(i) * 0.09) / 0.26
		if local <= 0.0 or local >= 1.0:
			continue
		var side: float = -1.0 if i % 2 == 0 else 1.0
		var spot := Vector2(side * half * (0.75 + 0.4 * FxPainter.hash01(e.text.length(), i)),
			(FxPainter.hash01(e.text.length(), i + 8) - 0.5) * 36.0)
		_star(canvas, at + spot, 12.0 * sin(PI * local), e.accent.lightened(0.5))


# --- primitives ----------------------------------------------------------------------------------

static func _live(e: FxEffect) -> bool:
	return e.ttl > 0.0 and e.age >= 0.0 and e.age < e.ttl


static func _a(color: Color, alpha: float) -> Color:
	return FxPainter.with_alpha(color, alpha)


static func _thrown(origin: Vector2, angle: float, speed: float, t: float) -> Vector2:
	return origin + Vector2.from_angle(angle) * speed * (1.0 - exp(-6.0 * t)) / 6.0 + Vector2(0.0, 320.0 * t * t)


static func _diamond(canvas: Object, at: Vector2, angle: float, length: float, width: float, color: Color) -> void:
	if color.a <= 0.003 or length < 0.25 or width < 0.25:
		return
	var d := Vector2.from_angle(angle)
	var n: Vector2 = d.orthogonal() * width
	Batch.quad(canvas, at + d * length, at + n, at - d * length * 0.55, at - n, color)


## A ray: fat near the root, a point at the tip.
static func _blade(canvas: Object, root: Vector2, angle: float, length: float, half: float, color: Color) -> void:
	if color.a <= 0.003 or length < 0.5 or half < 0.2:
		return
	var d := Vector2.from_angle(angle)
	var n: Vector2 = d.orthogonal() * half
	Batch.quad(canvas, root + d * length, root + d * length * 0.18 + n, root - d * half, root + d * length * 0.18 - n, color)


## A motion streak from a clear tail to a solid head.
static func _streak(canvas: Object, tail: Vector2, head: Vector2, width: float, tail_color: Color, head_color: Color) -> void:
	var along: Vector2 = head - tail
	if head_color.a <= 0.003 or along.length_squared() < 0.25:
		return
	var d: Vector2 = along.normalized()
	var n: Vector2 = d.orthogonal() * width * 0.5
	Batch.quad_shaded(canvas, tail, head + n, head + d * width, head - n, tail_color, head_color, head_color, head_color)


static func _star(canvas: Object, at: Vector2, radius: float, color: Color) -> void:
	for i: int in 4:
		_blade(canvas, at, float(i) * PI * 0.5, radius * (1.0 if i % 2 == 1 else 0.7), radius * 0.2, color)


static func _arc(canvas: Object, at: Vector2, radius: float, from: float, to: float, width: float, color: Color, steps: int, squash: float = SQUASH) -> void:
	if color.a <= 0.003:
		return
	var flat := Vector2(1.0, squash)
	for i: int in steps:
		var d0 := Vector2.from_angle(lerpf(from, to, float(i) / steps)) * flat
		var d1 := Vector2.from_angle(lerpf(from, to, float(i + 1) / steps)) * flat
		var inner: float = maxf(radius - width, 0.0)
		Batch.quad(canvas, at + d0 * radius, at + d1 * radius, at + d1 * inner, at + d0 * inner, color)


## Soft round light: full colour in the middle, clear at the rim. Four primitives.
static func _halo(canvas: Object, at: Vector2, rx: float, ry: float, color: Color) -> void:
	if color.a <= 0.003:
		return
	var clear := _a(color, 0.0)
	var flat := Vector2(rx, ry)
	for i: int in 4:
		var from: float = float(i) * PI * 0.5
		Batch.quad_shaded(canvas, at, at + Vector2.from_angle(from) * flat, at + Vector2.from_angle(from + PI * 0.25) * flat,
			at + Vector2.from_angle(from + PI * 0.5) * flat, color, clear, clear, clear)


## Upright light column: solid along its base centre, clear at the sides and the top.
static func _pillar(canvas: Object, base: Vector2, half: float, height: float, color: Color) -> void:
	if color.a <= 0.003 or height < 1.0:
		return
	var clear := _a(color, 0.0)
	var top: Vector2 = base + Vector2(0.0, -height)
	for side: float in [-1.0, 1.0]:
		var edge := Vector2(side * half, 0.0)
		Batch.quad_shaded(canvas, base, base + edge, top + edge, top, color, clear, clear, clear)
