class_name EnvironmentLayout
extends RefCounted
## Deterministic, data-only layout of The Hollow Reach environment (V05). Same bounds + seed +
## quality always yields the same layout (signature()). Nothing here touches the scene tree,
## simulation coordinates or the global RNG. Coordinates are presentation-local: the playfield
## `bounds` is ArenaView's logical rect, dressing extends beyond it.
##
## Occlusion rule: every prop with height (pillar, lantern, crystal, foliage, foreground blade)
## has a visual `rect` that never intersects the playfield. Flat decals (cracks, rubble, patches,
## stains) are flagged occlusion_safe: they lie on the floor and never hide an actor.

enum Kind { PILLAR, PILLAR_BROKEN, LANTERN, CRYSTAL, FOLIAGE, BLADES, REEDS, DEAD_TREE, SCAFFOLD, BLOCKS, BELL_ARCH, FORGE_DRUM, FLOATING_SHARD }
enum Layer { BACK, FRONT }
enum GlowKind { LANTERN_POOL, LANTERN_HALO, LANTERN_CORE, CRYSTAL_POOL, CRYSTAL_BLOOM }

## Half size of the dressed area around the playfield centre; covers 1920x1080 at scale 1.0.
const GROUND_HALF := Vector2(1000.0, 580.0)


class Stone extends RefCounted:
	var pts: PackedVector2Array = PackedVector2Array()
	var cols: PackedColorArray = PackedColorArray()
	var bevel: bool = false


class FloorDecal extends RefCounted:
	var polys: Array[PackedVector2Array] = []
	var colors: Array[Color] = []
	var outline: PackedVector2Array = PackedVector2Array()
	var occlusion_safe: bool = true


class Stain extends RefCounted:
	var center: Vector2 = Vector2.ZERO
	var radii: Vector2 = Vector2.ONE
	var color: Color = Color.BLACK


class Prop extends RefCounted:
	var kind: int = Kind.PILLAR
	var layer: int = Layer.BACK
	var foot: Vector2 = Vector2.ZERO
	var size: float = 1.0
	var height: float = 0.0
	var facing: float = 1.0
	var seed_value: int = 0
	var rect: Rect2 = Rect2()
	var occlusion_safe: bool = false
	## Alpha 0 keeps the stock colours.
	var tint: Color = Color(0, 0, 0, 0)


class Glow extends RefCounted:
	var kind: int = GlowKind.LANTERN_POOL
	var pos: Vector2 = Vector2.ZERO
	var radii: Vector2 = Vector2.ONE
	var color: Color = Color.WHITE
	var phase: float = 0.0
	var flicker: float = 0.0


var bounds: Rect2 = Rect2()
var ground: Rect2 = Rect2()
var seed_value: int = 0
var low: bool = false
var ring_center: Vector2 = Vector2.ZERO
var ring_rx: float = 0.0
var ring_ry: float = 0.0
var mortar_color: Color = VoidTokens.STONE_MORTAR
var ring_color: Color = VoidTokens.GOLD
var stones: Array[Stone] = []
var stains: Array[Stain] = []
var decals: Array[FloorDecal] = []
var chips: Array[FloorDecal] = []
var cracks_main: PackedVector2Array = PackedVector2Array()
var cracks_fine: PackedVector2Array = PackedVector2Array()
var cracks_hi: PackedVector2Array = PackedVector2Array()
var grit_light: PackedVector2Array = PackedVector2Array()
var grit_dark: PackedVector2Array = PackedVector2Array()
var props: Array[Prop] = []
var front_props: Array[Prop] = []
var glows: Array[Glow] = []
var _prop_counter: int = 0


static func build(b: Rect2, seed_in: int, low_quality: bool) -> EnvironmentLayout:
	var l := EnvironmentLayout.new()
	l.bounds = b
	l.seed_value = seed_in
	l.low = low_quality
	if b.size.x <= 0.0 or b.size.y <= 0.0:
		return l
	var c := b.get_center()
	l.ground = Rect2(c - GROUND_HALF, GROUND_HALF * 2.0).merge(b.grow(200.0))
	l.ring_center = c
	l.ring_rx = b.size.x * 0.2
	l.ring_ry = l.ring_rx * 0.6
	l._build_stones()
	l._build_stains()
	l._build_cracks()
	l._build_patches()
	l._build_chips()
	l._build_grit()
	l._build_props()
	l._build_front()
	EnvironmentDepth.sort_props(l.props)
	EnvironmentDepth.sort_props(l.front_props)
	return l


## True when a prop could hide an actor standing in the playfield.
static func violates_playfield(p: Prop, playfield: Rect2) -> bool:
	return not p.occlusion_safe and p.rect.intersects(playfield)


func is_empty() -> bool:
	return ground.size.x <= 0.0


## Approximate number of CanvasItem draw commands this layout issues (used to compare qualities).
func draw_op_estimate() -> int:
	if is_empty():
		return 0
	var ops: int = 1
	for s: Stone in stones:
		ops += 3 if s.bevel else 1
	ops += stains.size() * 3
	ops += 3
	for d: FloorDecal in decals:
		ops += d.polys.size() + 1
	for d: FloorDecal in chips:
		ops += d.polys.size()
	ops += 2 + (24 if low else 48) # ring, ticks, runes, brackets
	for p: Prop in props:
		ops += _prop_ops(p)
	for p: Prop in front_props:
		ops += _prop_ops(p)
	return ops


func _prop_ops(p: Prop) -> int:
	match p.kind:
		Kind.PILLAR, Kind.PILLAR_BROKEN:
			return 6 if low else 16
		Kind.LANTERN:
			return 14
		Kind.CRYSTAL:
			return 10 if low else 22
		Kind.FOLIAGE:
			return 8 if low else 24
		_:
			return 8 if low else 16


## SHA-256 over every numeric value of the layout, so a test can prove reproducibility.
func signature() -> String:
	var v := PackedFloat32Array()
	v.append_array(PackedFloat32Array([bounds.position.x, bounds.position.y, bounds.size.x, bounds.size.y, float(seed_value), 1.0 if low else 0.0]))
	for s: Stone in stones:
		for pt: Vector2 in s.pts:
			v.append(pt.x)
			v.append(pt.y)
		v.append(s.cols[0].r)
	for d: FloorDecal in decals + chips:
		for poly: PackedVector2Array in d.polys:
			for pt: Vector2 in poly:
				v.append(pt.x)
				v.append(pt.y)
	for st: Stain in stains:
		v.append_array(PackedFloat32Array([st.center.x, st.center.y, st.radii.x, st.radii.y]))
	for pt: Vector2 in cracks_main + cracks_fine + grit_light + grit_dark:
		v.append(pt.x)
		v.append(pt.y)
	for p: Prop in props + front_props:
		v.append_array(PackedFloat32Array([float(p.kind), p.foot.x, p.foot.y, p.size, p.height, float(p.seed_value)]))
	for g: Glow in glows:
		v.append_array(PackedFloat32Array([float(g.kind), g.pos.x, g.pos.y, g.radii.x, g.radii.y, g.phase]))
	var ctx := HashingContext.new()
	ctx.start(HashingContext.HASH_SHA256)
	ctx.update(v.to_byte_array())
	return ctx.finish().hex_encode()


func ring_norm(p: Vector2) -> float:
	return ((p - ring_center) / Vector2(ring_rx, ring_ry)).length()


func distance_outside(p: Vector2) -> float:
	var dx := maxf(maxf(bounds.position.x - p.x, p.x - bounds.end.x), 0.0)
	var dy := maxf(maxf(bounds.position.y - p.y, p.y - bounds.end.y), 0.0)
	return Vector2(dx, dy).length()


## Light multiplier: calm bright centre, edge band slightly worn, darkness grows outside.
func tone_at(p: Vector2) -> float:
	var f: float = 1.0 - 0.62 * smoothstep(0.0, 520.0, distance_outside(p))
	if bounds.has_point(p) and not bounds.grow(-70.0).has_point(p):
		f *= 0.94
	var c := (p - bounds.get_center()) / (bounds.size * 0.5)
	return f * (1.0 + 0.12 * (1.0 - clampf(c.length(), 0.0, 1.0)))


func _rng(salt: int) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = seed_value * 1000003 + salt * 7919 + 17
	return r


func _shade(c: Color, k: float) -> Color:
	return Color(minf(c.r * k, 1.0), minf(c.g * k, 1.0), minf(c.b * k, 1.0), c.a)


func _ground_point(r: RandomNumberGenerator, min_ring: float) -> Vector2:
	var p := Vector2.ZERO
	for i: int in range(30):
		p = ground.position + Vector2(r.randf(), r.randf()) * ground.size
		if ring_norm(p) >= min_ring:
			return p
	return p


func _build_stones() -> void:
	var r := _rng(1)
	var k: float = 1.9 if low else 1.0
	var y := ground.position.y
	while y < ground.end.y:
		var h := r.randf_range(56.0, 100.0) * k
		var x := ground.position.x - r.randf_range(0.0, 140.0)
		while x < ground.end.x:
			var w := r.randf_range(90.0, 200.0) * k
			if not low and r.randf() < 0.22:
				var split := h * r.randf_range(0.35, 0.65)
				stones.append(_make_stone(r, Rect2(x, y, w, split)))
				stones.append(_make_stone(r, Rect2(x, y + split, w, h - split)))
			else:
				stones.append(_make_stone(r, Rect2(x, y, w, h)))
			x += w
		y += h


func _make_stone(r: RandomNumberGenerator, rc: Rect2) -> Stone:
	var gap: float = 1.6
	var jit: float = 0.0 if low else 2.6
	var s := Stone.new()
	var tl := rc.position + Vector2(gap, gap) + Vector2(r.randf_range(-jit, jit), r.randf_range(-jit, jit))
	var tr := Vector2(rc.end.x - gap, rc.position.y + gap) + Vector2(r.randf_range(-jit, jit), r.randf_range(-jit, jit))
	var br := rc.end - Vector2(gap, gap) + Vector2(r.randf_range(-jit, jit), r.randf_range(-jit, jit))
	var bl := Vector2(rc.position.x + gap, rc.end.y - gap) + Vector2(r.randf_range(-jit, jit), r.randf_range(-jit, jit))
	s.pts = PackedVector2Array([tl, tr, br, bl])
	var centre := rc.get_center()
	var t := pow(r.randf(), 1.3)
	if ring_norm(centre) < 1.3:
		t *= 0.5
	var base := VoidTokens.STONE_FLOOR.lerp(VoidTokens.STONE_FLOOR_LIGHT, t)
	var tint := r.randf()
	if tint < 0.12:
		base = base.lerp(Color("2d2a2a"), 0.4)
	elif tint < 0.2:
		base = base.lerp(Color("2a2442"), 0.35)
	base = _shade(base, tone_at(centre))
	s.cols = PackedColorArray([_shade(base, 1.1), _shade(base, 1.1), _shade(base, 0.9), _shade(base, 0.9)])
	s.bevel = not low
	return s


func _build_stains() -> void:
	var r := _rng(2)
	for i: int in range(4 if low else 9):
		var st := Stain.new()
		st.center = _ground_point(r, 1.3)
		st.radii = Vector2(r.randf_range(90.0, 220.0), r.randf_range(40.0, 100.0))
		st.color = Color(VoidTokens.OUTLINE, 0.04)
		stains.append(st)


func _build_cracks() -> void:
	var r := _rng(3)
	for i: int in range(8 if low else 24):
		_crack_walk(r, _ground_point(r, 1.25), r.randf() * TAU, r.randi_range(5, 11), true)
	for p: Vector2 in cracks_main:
		cracks_hi.append(p + Vector2(1.2, 1.2))
	if low:
		cracks_hi.clear()


func _crack_walk(r: RandomNumberGenerator, from: Vector2, angle: float, segs: int, allow_branch: bool) -> void:
	var p := from
	var a := angle
	for i: int in range(segs):
		a += r.randf_range(-0.55, 0.55)
		var q := p + Vector2.from_angle(a) * r.randf_range(12.0, 26.0)
		if allow_branch:
			cracks_main.append(p)
			cracks_main.append(q)
		else:
			cracks_fine.append(p)
			cracks_fine.append(q)
		if allow_branch and not low and r.randf() < 0.18:
			_crack_walk(r, q, a + r.randf_range(0.6, 1.2) * (1.0 if r.randf() < 0.5 else -1.0), r.randi_range(2, 4), false)
		p = q


func _build_patches() -> void:
	var r := _rng(4)
	var area := bounds.grow(120.0)
	for i: int in range(3 if low else 7):
		var centre := area.position + Vector2(r.randf(), r.randf()) * area.size
		for t: int in range(20):
			if ring_norm(centre) > 1.5:
				break
			centre = area.position + Vector2(r.randf(), r.randf()) * area.size
		var d := FloorDecal.new()
		var blob := PackedVector2Array()
		var n: int = 9
		var r0 := r.randf_range(22.0, 44.0)
		for j: int in range(n):
			var ang := TAU * float(j) / float(n)
			blob.append(centre + Vector2(cos(ang), sin(ang) * 0.6) * r0 * r.randf_range(0.7, 1.2))
		d.polys.append(blob)
		d.colors.append(Color(VoidTokens.STONE_FLOOR.darkened(0.4), 0.78))
		for j: int in range(3 if low else 6):
			var q := centre + Vector2(r.randf_range(-r0, r0) * 0.5, r.randf_range(-r0, r0) * 0.3)
			var rad := r.randf_range(5.0, 11.0)
			d.polys.append(PackedVector2Array([q + Vector2(-rad, rad * 0.4), q + Vector2(-rad * 0.3, -rad * 0.6), q + Vector2(rad, -rad * 0.1), q + Vector2(rad * 0.7, rad * 0.5)]))
			d.colors.append(_shade(VoidTokens.STONE_FLOOR_LIGHT, r.randf_range(0.8, 1.2)))
		d.outline = blob.duplicate()
		d.outline.append(blob[0])
		decals.append(d)


func _build_chips() -> void:
	var r := _rng(5)
	var area := bounds.grow(170.0)
	for i: int in range(12 if low else 34):
		var p := area.position + Vector2(r.randf(), r.randf()) * area.size
		if ring_norm(p) < 1.3:
			continue
		var rad := r.randf_range(3.0, 8.0)
		var poly := PackedVector2Array([
			p + Vector2(-rad, rad * 0.3), p + Vector2(-rad * 0.2, -rad * 0.6),
			p + Vector2(rad, -rad * 0.2), p + Vector2(rad * 0.6, rad * 0.5)])
		var d := FloorDecal.new()
		var shadow := PackedVector2Array()
		for q: Vector2 in poly:
			shadow.append(q + Vector2(2.0, 2.0))
		d.polys.append(shadow)
		d.colors.append(Color(VoidTokens.OUTLINE, 0.45))
		d.polys.append(poly)
		d.colors.append(_shade(VoidTokens.STONE_FLOOR_LIGHT, r.randf_range(0.85, 1.35) * tone_at(p)))
		chips.append(d)


func _build_grit() -> void:
	var r := _rng(6)
	for i: int in range(150 if low else 600):
		var p := ground.position + Vector2(r.randf(), r.randf()) * ground.size
		var seg := PackedVector2Array([p, p + Vector2(r.randf_range(1.0, 3.0), r.randf_range(-0.6, 0.6))])
		if r.randf() < 0.55:
			grit_dark.append_array(seg)
		else:
			grit_light.append_array(seg)


func _add_prop(kind: int, foot: Vector2, size: float, height: float, layer: int = Layer.BACK) -> Prop:
	var c := bounds.get_center()
	var half := bounds.size * 0.5
	var p := Prop.new()
	p.kind = kind
	p.layer = layer
	p.foot = foot
	p.size = size
	p.height = height
	p.facing = 1.0 if c.x >= foot.x else -1.0
	_prop_counter += 1
	p.seed_value = seed_value * 31 + _prop_counter * 97
	p.rect = _prop_rect(p)
	var tries: int = 0
	while p.rect.intersects(bounds) and tries < 60:
		var away := p.foot - c
		if absf(away.x) / half.x >= absf(away.y) / half.y:
			p.foot.x += 8.0 * (1.0 if away.x >= 0.0 else -1.0)
		else:
			p.foot.y += 8.0 * (1.0 if away.y >= 0.0 else -1.0)
		p.rect = _prop_rect(p)
		tries += 1
	if p.rect.intersects(bounds):
		return null
	if layer == Layer.FRONT:
		front_props.append(p)
	else:
		props.append(p)
		_add_glows(p)
	return p


func _prop_rect(p: Prop) -> Rect2:
	var f := p.foot
	match p.kind:
		Kind.PILLAR, Kind.PILLAR_BROKEN:
			return Rect2(f.x - p.size * 0.72, f.y - p.height - 14.0, p.size * 1.44, p.height + 22.0)
		Kind.LANTERN:
			return Rect2(f.x - 20.0 * p.size, f.y - 102.0 * p.size, 40.0 * p.size, 110.0 * p.size)
		Kind.CRYSTAL:
			var w := p.height * 1.1
			return Rect2(f.x - w * 0.5, f.y - p.height - 6.0, w, p.height + 12.0)
		Kind.REEDS:
			return Rect2(f.x - p.size, f.y - p.height - 8.0, p.size * 2.0, p.height + 14.0)
		Kind.DEAD_TREE:
			return Rect2(f.x - p.height * 0.45, f.y - p.height - 8.0, p.height * 0.9, p.height + 16.0)
		Kind.FLOATING_SHARD:
			return Rect2(f.x - p.size - 2.0, f.y - p.height - 2.0, 2.0 * p.size + 4.0, p.height + 4.0)
		Kind.BELL_ARCH, Kind.FORGE_DRUM:
			return Rect2(f.x - p.size * 0.6, f.y - p.height - 8, p.size * 1.2, p.height + 15)
		Kind.SCAFFOLD:
			return Rect2(f.x - p.size * 0.8, f.y - p.height - 16.0, p.size * 1.6, p.height + 26.0)
		Kind.BLOCKS:
			return Rect2(f.x - p.size * 1.2, f.y - p.size * 1.5, p.size * 2.4, p.size * 1.5 + 10.0)
		Kind.FOLIAGE:
			return Rect2(f.x - p.size * 1.15, f.y - p.size * 1.35, p.size * 2.3, p.size * 1.35 + 8.0)
		_:
			return Rect2(f.x - p.size, f.y - p.height, p.size * 2.0, p.height + 4.0)


func _add_glows(p: Prop) -> void:
	var r := _rng(100 + _prop_counter)
	if p.kind == Kind.LANTERN:
		var head := p.foot + Vector2(0.0, -80.0 * p.size)
		_glow(GlowKind.LANTERN_POOL, p.foot + Vector2(0.0, 8.0), Vector2(330.0, 190.0) * p.size, Color(VoidTokens.LANTERN_AMBER, 0.27), r)
		if not low:
			_glow(GlowKind.LANTERN_HALO, head, Vector2(150.0, 150.0) * p.size, Color(VoidTokens.LANTERN_AMBER, 0.38), r)
		_glow(GlowKind.LANTERN_CORE, head, Vector2(46.0, 46.0) * p.size, Color(1.0, 0.8, 0.45, 0.6), r)
	elif p.kind == Kind.CRYSTAL and not low:
		_glow(GlowKind.CRYSTAL_POOL, p.foot + Vector2(0.0, 4.0), Vector2(1.9, 1.0) * p.height * 1.3, Color(VoidTokens.CRYSTAL_VIOLET, 0.13), r)
		_glow(GlowKind.CRYSTAL_BLOOM, p.foot + Vector2(0.0, -p.height * 0.5), Vector2(1.0, 1.0) * p.height * 0.8, Color(VoidTokens.CRYSTAL_VIOLET, 0.28), r)


func _glow(kind: int, pos: Vector2, radii: Vector2, color: Color, r: RandomNumberGenerator) -> void:
	var g := Glow.new()
	g.kind = kind
	g.pos = pos
	g.radii = radii
	g.color = color
	g.phase = r.randf()
	g.flicker = 0.0 if kind == GlowKind.LANTERN_POOL and low else 0.14
	glows.append(g)


func _build_props() -> void:
	var r := _rng(7)
	var c := bounds.get_center()
	var hx := bounds.size.x * 0.5
	var hy := bounds.size.y * 0.5
	var top := bounds.position.y
	var bottom := bounds.end.y
	for sx: float in [-1.0, 1.0]:
		var j := Vector2(r.randf_range(-24.0, 24.0), r.randf_range(-10.0, 10.0))
		# Top row frames the open centre: tall pillars, one lantern each, low red growth.
		_add_prop(Kind.PILLAR, Vector2(c.x + sx * hx * 0.6, top - 22.0) + j, r.randf_range(54.0, 64.0), r.randf_range(150.0, 190.0))
		_add_prop(Kind.PILLAR_BROKEN, Vector2(c.x + sx * (hx + 20.0), top - 28.0) + j, 62.0, r.randf_range(130.0, 160.0))
		_add_prop(Kind.LANTERN, Vector2(c.x + sx * hx * 0.38, top - 20.0) + j * 0.5, 1.15, 0.0)
		_add_prop(Kind.FOLIAGE, Vector2(c.x + sx * hx * 0.5, top - 12.0) + j, r.randf_range(44.0, 56.0), 0.0)
		_add_prop(Kind.FOLIAGE, Vector2(c.x + sx * hx * 0.84, top - 10.0) + j, r.randf_range(44.0, 58.0), 0.0)
		# Sides: pillars, a lantern, one big violet cluster, foliage tucked at the pillar feet.
		_add_prop(Kind.PILLAR, Vector2(c.x + sx * (hx + 46.0), c.y - hy * 0.52) + j, 58.0, r.randf_range(140.0, 175.0))
		_add_prop(Kind.PILLAR_BROKEN, Vector2(c.x + sx * (hx + 46.0), c.y + hy * 0.64) + j, 58.0, r.randf_range(110.0, 140.0))
		_add_prop(Kind.FOLIAGE, Vector2(c.x + sx * (hx + 40.0), c.y + hy * 0.4) + j, r.randf_range(46.0, 60.0), 0.0)
		_add_prop(Kind.FOLIAGE, Vector2(c.x + sx * (hx + 52.0), c.y - hy * 0.86) + j, r.randf_range(46.0, 60.0), 0.0)
		# Outer tier for wide fits.
		_add_prop(Kind.PILLAR, Vector2(c.x + sx * (hx + 220.0), c.y - hy * 0.7) + j, 56.0, 150.0)
		_add_prop(Kind.PILLAR_BROKEN, Vector2(c.x + sx * (hx + 240.0), c.y + hy * 0.85) + j, 56.0, 110.0)
		# Bottom stays low so nothing rises into the playfield.
		_add_prop(Kind.FOLIAGE, Vector2(c.x + sx * hx * 0.3, bottom + 40.0) + j, r.randf_range(42.0, 52.0), 0.0)
		_add_prop(Kind.FOLIAGE, Vector2(c.x + sx * hx * 0.92, bottom + 46.0) + j, r.randf_range(44.0, 56.0), 0.0)
	# Asymmetric focal pieces: lanterns and violet clusters differ left/right.
	_add_prop(Kind.LANTERN, Vector2(c.x - hx - 34.0, c.y + hy * 0.02), 1.15, 0.0)
	_add_prop(Kind.LANTERN, Vector2(c.x + hx + 36.0, c.y - hy * 0.12), 1.15, 0.0)
	_add_prop(Kind.LANTERN, Vector2(c.x - hx * 0.48, bottom + 100.0), 1.0, 0.0)
	_add_prop(Kind.CRYSTAL, Vector2(c.x - hx - 104.0, c.y + hy * 0.3), 90.0, 90.0)
	_add_prop(Kind.CRYSTAL, Vector2(c.x - hx - 70.0, c.y - hy * 0.2), 52.0, 52.0)
	_add_prop(Kind.CRYSTAL, Vector2(c.x + hx + 110.0, c.y + hy * 0.12), 100.0, 100.0)
	_add_prop(Kind.CRYSTAL, Vector2(c.x + hx * 0.62, bottom + 64.0), 54.0, 54.0)
	_add_prop(Kind.CRYSTAL, Vector2(c.x + hx * 0.12, top - 16.0), 48.0, 48.0)
	# Scatter fills gaps beyond the fixed slots.
	var wanted: int = 4 if low else 9
	var attempts: int = 0
	while wanted > 0 and attempts < 200:
		attempts += 1
		var p := ground.position + Vector2(r.randf(), r.randf()) * ground.size
		if bounds.grow(80.0).has_point(p) or not ground.grow(-40.0).has_point(p):
			continue
		var close := false
		for q: Prop in props:
			if q.foot.distance_to(p) < 120.0:
				close = true
				break
		if close:
			continue
		var roll := r.randf()
		var made: Prop
		if roll < 0.4:
			made = _add_prop(Kind.FOLIAGE, p, r.randf_range(36.0, 60.0), 0.0)
		elif roll < 0.75:
			var h := r.randf_range(40.0, 90.0)
			made = _add_prop(Kind.CRYSTAL, p, h, h)
		else:
			made = _add_prop(Kind.PILLAR_BROKEN, p, 46.0, r.randf_range(70.0, 110.0))
		if made != null:
			wanted -= 1


func _build_front() -> void:
	var r := _rng(8)
	var step: float = 330.0 if low else 190.0
	var x := ground.position.x + 60.0
	while x < ground.end.x:
		_add_prop(Kind.BLADES, Vector2(x + r.randf_range(-40.0, 40.0), ground.end.y + 8.0), r.randf_range(50.0, 80.0), r.randf_range(90.0, 150.0), Layer.FRONT)
		x += step * r.randf_range(0.8, 1.2)
	var c := bounds.get_center()
	for sx: float in [-1.0, 1.0]:
		_add_prop(Kind.BLADES, Vector2(c.x + sx * (bounds.size.x * 0.5 + 330.0), c.y + bounds.size.y * 0.5 + 250.0), 90.0, 200.0, Layer.FRONT)
		_add_prop(Kind.BLADES, Vector2(c.x + sx * (bounds.size.x * 0.5 + 360.0), c.y - bounds.size.y * 0.5 - 60.0), 70.0, 150.0, Layer.FRONT)
