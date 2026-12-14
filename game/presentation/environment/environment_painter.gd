class_name EnvironmentPainter
extends RefCounted
## Stateless drawing routines for the environment layers. Everything is drawn with CanvasItem
## primitives (vertex-coloured polygons, polylines) from VoidTokens colours; no external art.

const _RIM := Color(0.62, 0.7, 0.85, 0.09)
# V0.9.3: quieter, lifted local stone behind the playable silhouettes.
# A fixed ground-only treatment, not a character light or screen-space filter.
const PLAYFIELD_STONE_TINT := Color("5c5e6a")
const PLAYFIELD_STONE_ALPHA: float = 0.65
const PLAYFIELD_STONE_FADE: float = 100.0


static func _shade(c: Color, k: float) -> Color:
	return Color(minf(c.r * k, 1.0), minf(c.g * k, 1.0), minf(c.b * k, 1.0), c.a)


static func ellipse_points(c: Vector2, rx: float, ry: float, n: int) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i: int in range(n + 1):
		var a := TAU * float(i) / float(n)
		pts.append(c + Vector2(cos(a) * rx, sin(a) * ry))
	return pts


# --- Ground ------------------------------------------------------------------------------------

static func draw_ground(ci: CanvasItem, l: EnvironmentLayout) -> void:
	if l.is_empty():
		return
	ci.draw_rect(l.ground, VoidTokens.STONE_MORTAR, true)
	for s: EnvironmentLayout.Stone in l.stones:
		ci.draw_polygon(s.pts, s.cols)
		if s.bevel:
			ci.draw_line(s.pts[0], s.pts[1], _RIM, 1.0)
			ci.draw_line(s.pts[3], s.pts[2], Color(0.0, 0.0, 0.0, 0.28), 1.5)
	for st: EnvironmentLayout.Stain in l.stains:
		ci.draw_set_transform(st.center, 0.0, Vector2(1.0, st.radii.y / st.radii.x))
		for k: float in [1.0, 0.7, 0.4]:
			ci.draw_circle(Vector2.ZERO, st.radii.x * k, st.color)
		ci.draw_set_transform(Vector2.ZERO)
	if l.cracks_hi.size() >= 2:
		ci.draw_multiline(l.cracks_hi, Color(0.6, 0.7, 0.9, 0.08), 1.0)
	if l.cracks_main.size() >= 2:
		ci.draw_multiline(l.cracks_main, Color(VoidTokens.OUTLINE, 0.75), 1.7, true)
	if l.cracks_fine.size() >= 2:
		ci.draw_multiline(l.cracks_fine, Color(VoidTokens.OUTLINE, 0.5), 1.0, true)
	for d: EnvironmentLayout.FloorDecal in l.decals:
		for i: int in range(d.polys.size()):
			ci.draw_colored_polygon(d.polys[i], d.colors[i])
		if d.outline.size() > 1:
			ci.draw_polyline(d.outline, Color(0.62, 0.7, 0.85, 0.14), 1.2)
	if l.grit_dark.size() >= 2:
		ci.draw_multiline(l.grit_dark, Color(0.0, 0.0, 0.0, 0.3), 1.0)
	if l.grit_light.size() >= 2:
		ci.draw_multiline(l.grit_light, Color(0.6, 0.66, 0.78, 0.09), 1.0)
	for d: EnvironmentLayout.FloorDecal in l.chips:
		for i: int in range(d.polys.size()):
			ci.draw_colored_polygon(d.polys[i], d.colors[i])
	# Reduce the contrast of stone seams, cracks, grit and patches together.
	# Draw before the ring/edge marks, props, glows and actors: those remain unchanged.
	for cell: Dictionary in playfield_stone_cells(l):
		ci.draw_polygon(cell["points"], cell["colors"])
	_draw_ring(ci, l)
	_draw_edge_marks(ci, l.bounds)


## Static nine-cell vertex-alpha wash: opaque stone detail remains underneath,
## with a constant-strength inner zone and a soft perimeter fade. Extend the
## inner zone above the feet bounds so a player at the top edge also reads.
## Clip to the existing ground; no layout/position or RNG mutation.
static func playfield_stone_cells(l: EnvironmentLayout) -> Array[Dictionary]:
	var cells: Array[Dictionary] = []
	if l.is_empty():
		return cells
	var core := l.bounds.grow_individual(32.0, 128.0, 32.0, 24.0).intersection(l.ground)
	if not core.has_area():
		return cells
	var outer := core.grow(PLAYFIELD_STONE_FADE).intersection(l.ground)
	var xs: Array[float] = [outer.position.x, core.position.x, core.end.x, outer.end.x]
	var ys: Array[float] = [outer.position.y, core.position.y, core.end.y, outer.end.y]
	var weights: Array[float] = [0.0, 1.0, 1.0, 0.0]
	for y: int in range(3):
		for x: int in range(3):
			if xs[x+1] <= xs[x] or ys[y+1] <= ys[y]:
				continue
			var pts := PackedVector2Array([Vector2(xs[x],ys[y]), Vector2(xs[x+1],ys[y]), Vector2(xs[x+1],ys[y+1]), Vector2(xs[x],ys[y+1])])
			var cols := PackedColorArray()
			for corner: Vector2i in [Vector2i(x,y), Vector2i(x+1,y), Vector2i(x+1,y+1), Vector2i(x,y+1)]:
				cols.append(Color(PLAYFIELD_STONE_TINT, PLAYFIELD_STONE_ALPHA * weights[corner.x] * weights[corner.y]))
			cells.append({"points": pts, "colors": cols})
	return cells


static func _draw_ring(ci: CanvasItem, l: EnvironmentLayout) -> void:
	var c := l.ring_center
	var n: int = 48 if l.low else 96
	var gold := VoidTokens.GOLD
	var disc := ellipse_points(c, l.ring_rx, l.ring_ry, n)
	ci.draw_colored_polygon(disc, Color(gold, 0.028))
	ci.draw_polyline(ellipse_points(c + Vector2(0.0, 2.0), l.ring_rx, l.ring_ry, n), Color(VoidTokens.OUTLINE, 0.5), 3.4, true)
	ci.draw_polyline(ellipse_points(c, l.ring_rx, l.ring_ry, n), Color(VoidTokens.GOLD_DEEP.lerp(gold, 0.5), 0.6), 2.6, true)
	var rx2 := l.ring_rx - 16.0
	var ry2 := l.ring_ry - 16.0 * 0.6
	ci.draw_polyline(ellipse_points(c, rx2, ry2, n), Color(gold, 0.34), 1.2, true)
	ci.draw_polyline(ellipse_points(c, l.ring_rx * 0.5, l.ring_ry * 0.5, n), Color(gold, 0.2), 1.4, true)
	var ticks := PackedVector2Array()
	var count: int = 12 if l.low else 24
	for i: int in range(count):
		var a := TAU * float(i) / float(count)
		var d := Vector2(cos(a), sin(a))
		ticks.append(c + d * Vector2(l.ring_rx - 16.0, l.ring_ry - 9.6))
		ticks.append(c + d * Vector2(l.ring_rx, l.ring_ry))
	ci.draw_multiline(ticks, Color(gold, 0.3), 1.3, true)
	if not l.low:
		for i: int in range(8):
			var a := TAU * (float(i) + 0.5) / 8.0
			var q := c + Vector2(cos(a), sin(a)) * Vector2(l.ring_rx * 0.75, l.ring_ry * 0.75)
			ci.draw_colored_polygon(PackedVector2Array([q + Vector2(0, -6), q + Vector2(5, 0), q + Vector2(0, 6), q + Vector2(-5, 0)]), Color(gold, 0.34))


## Faint corner brackets and edge midpoints mark the playfield (spawn edges) without a hard frame.
static func _draw_edge_marks(ci: CanvasItem, b: Rect2) -> void:
	var col := Color(VoidTokens.GOLD_DEEP, 0.32)
	var segs := PackedVector2Array()
	var arm: float = 44.0
	var inset: float = 6.0
	var corners: Array[Vector2] = [b.position, Vector2(b.end.x, b.position.y), b.end, Vector2(b.position.x, b.end.y)]
	var dirs: Array[Vector2] = [Vector2(1, 1), Vector2(-1, 1), Vector2(-1, -1), Vector2(1, -1)]
	for i: int in range(4):
		var o := corners[i] + dirs[i] * inset
		segs.append(o)
		segs.append(o + Vector2(dirs[i].x * arm, 0.0))
		segs.append(o)
		segs.append(o + Vector2(0.0, dirs[i].y * arm))
	var c := b.get_center()
	for m: Array in [[Vector2(c.x, b.position.y + inset), Vector2(1, 0)], [Vector2(c.x, b.end.y - inset), Vector2(1, 0)], [Vector2(b.position.x + inset, c.y), Vector2(0, 1)], [Vector2(b.end.x - inset, c.y), Vector2(0, 1)]]:
		var o: Vector2 = m[0]
		var d: Vector2 = m[1]
		segs.append(o - d * 14.0)
		segs.append(o + d * 14.0)
	ci.draw_multiline(segs, col, 1.5, true)


# --- Props -------------------------------------------------------------------------------------

static func draw_props(ci: CanvasItem, list: Array[EnvironmentLayout.Prop], low: bool) -> void:
	for p: EnvironmentLayout.Prop in list:
		match p.kind:
			EnvironmentLayout.Kind.PILLAR, EnvironmentLayout.Kind.PILLAR_BROKEN:
				_draw_pillar(ci, p, low)
			EnvironmentLayout.Kind.LANTERN:
				_draw_lantern(ci, p)
			EnvironmentLayout.Kind.CRYSTAL:
				_draw_crystal(ci, p, low)
			EnvironmentLayout.Kind.FOLIAGE:
				_draw_foliage(ci, p, low)
			_:
				_draw_blades(ci, p, low)


static func _shadow(ci: CanvasItem, foot: Vector2, width: float, alpha: float) -> void:
	ci.draw_colored_polygon(ellipse_points(foot, width * 0.5, width * 0.15, 14), Color(VoidTokens.OUTLINE, alpha * 0.5))
	ci.draw_colored_polygon(ellipse_points(foot, width * 0.34, width * 0.1, 12), Color(VoidTokens.OUTLINE, alpha * 0.6))


static func _draw_pillar(ci: CanvasItem, p: EnvironmentLayout.Prop, low: bool) -> void:
	var r := RandomNumberGenerator.new()
	r.seed = p.seed_value
	var f := p.foot
	var w := p.size
	var broken := p.kind == EnvironmentLayout.Kind.PILLAR_BROKEN
	var h := p.height
	var lit := VoidTokens.PANEL_EDGE.darkened(0.05)
	var dark := VoidTokens.STONE_FLOOR_LIGHT.darkened(0.2)
	_shadow(ci, f + Vector2(0.0, 3.0), w * 1.7, 0.6)
	# Plinth.
	var plinth := PackedVector2Array([f + Vector2(-w * 0.72, 4.0), f + Vector2(w * 0.72, 4.0), f + Vector2(w * 0.66, -14.0), f + Vector2(-w * 0.66, -14.0)])
	ci.draw_polygon(plinth, PackedColorArray([dark, dark, _shade(dark, 1.35), _shade(dark, 1.35)]))
	ci.draw_polyline(PackedVector2Array([plinth[0], plinth[1], plinth[2], plinth[3], plinth[0]]), Color(VoidTokens.OUTLINE, 0.85), 2.0)
	# Shaft (jagged top when broken).
	var top_y := f.y - h
	var pts := PackedVector2Array([f + Vector2(-w * 0.5, -12.0), f + Vector2(w * 0.5, -12.0), Vector2(f.x + w * 0.46, top_y)])
	if broken:
		var n: int = 5
		for i: int in range(1, n):
			var t := float(i) / float(n)
			pts.append(Vector2(f.x + w * 0.46 - w * 0.92 * t, top_y - r.randf_range(0.0, 20.0)))
	pts.append(Vector2(f.x - w * 0.46, top_y))
	var cols := PackedColorArray()
	for q: Vector2 in pts:
		var side := clampf(((q.x - f.x) / (w * 0.5)) * p.facing * 0.5 + 0.5, 0.0, 1.0)
		var k := 1.0 + 0.12 * clampf((f.y - q.y) / maxf(h, 1.0), 0.0, 1.0)
		cols.append(_shade(dark.lerp(lit, side), k))
	ci.draw_polygon(pts, cols)
	# Masonry courses and joints.
	var course: float = 34.0 if not low else 68.0
	var cy := f.y - 12.0 - course
	while cy > top_y + 6.0:
		var half := w * (0.5 - 0.04 * (f.y - cy) / maxf(h, 1.0))
		ci.draw_line(Vector2(f.x - half, cy), Vector2(f.x + half, cy), Color(VoidTokens.OUTLINE, 0.4), 1.2)
		if not low:
			var jx := f.x + r.randf_range(-half * 0.6, half * 0.6)
			ci.draw_line(Vector2(jx, cy), Vector2(jx, cy + course), Color(VoidTokens.OUTLINE, 0.28), 1.0)
		cy -= course
	# Edge light facing the playfield centre, shade on the far side, outline.
	var lit_x := f.x + p.facing * w * 0.5
	ci.draw_line(Vector2(lit_x - p.facing * 1.5, f.y - 14.0), Vector2(f.x + p.facing * w * 0.46 - p.facing * 1.5, top_y + 2.0), Color(VoidTokens.LANTERN_AMBER, 0.2), 2.0)
	var closed := pts.duplicate()
	closed.append(pts[0])
	ci.draw_polyline(closed, Color(VoidTokens.OUTLINE, 0.85), 2.0)
	if not low:
		var cx := f.x + r.randf_range(-w * 0.25, w * 0.25)
		var cy0 := f.y - h * r.randf_range(0.3, 0.6)
		ci.draw_polyline(PackedVector2Array([Vector2(cx, cy0), Vector2(cx + 5.0, cy0 - 12.0), Vector2(cx - 3.0, cy0 - 22.0), Vector2(cx + 4.0, cy0 - 36.0)]), Color(VoidTokens.OUTLINE, 0.7), 1.4, true)
	if broken:
		for i: int in range(3):
			var q := f + Vector2(r.randf_range(-w * 0.9, w * 0.9), r.randf_range(2.0, 10.0))
			var s := r.randf_range(5.0, 11.0)
			ci.draw_colored_polygon(PackedVector2Array([q + Vector2(-s, 0), q + Vector2(-s * 0.3, -s * 0.8), q + Vector2(s, -s * 0.2), q + Vector2(s * 0.7, s * 0.4)]), _shade(dark, r.randf_range(1.0, 1.5)))
	else:
		var cap := PackedVector2Array([Vector2(f.x - w * 0.64, top_y + 12.0), Vector2(f.x + w * 0.64, top_y + 12.0), Vector2(f.x + w * 0.62, top_y - 6.0), Vector2(f.x - w * 0.62, top_y - 6.0)])
		ci.draw_polygon(cap, PackedColorArray([dark, dark, _shade(lit, 1.2), _shade(lit, 1.2)]))
		ci.draw_polyline(PackedVector2Array([cap[0], cap[1], cap[2], cap[3], cap[0]]), Color(VoidTokens.OUTLINE, 0.85), 2.0)


static func _draw_lantern(ci: CanvasItem, p: EnvironmentLayout.Prop) -> void:
	var f := p.foot
	var s := p.size
	var head := f + Vector2(0.0, -80.0 * s)
	_shadow(ci, f + Vector2(0.0, 2.0), 46.0 * s, 0.6)
	var base := Rect2(f + Vector2(-15.0 * s, -12.0 * s), Vector2(30.0 * s, 14.0 * s))
	var stone := VoidTokens.STONE_FLOOR_LIGHT.lightened(0.05)
	ci.draw_polygon(PackedVector2Array([base.position, Vector2(base.end.x, base.position.y), base.end, Vector2(base.position.x, base.end.y)]), PackedColorArray([_shade(stone, 1.4), _shade(stone, 1.4), stone, stone]))
	ci.draw_rect(base, Color(VoidTokens.OUTLINE, 0.85), false, 1.8)
	ci.draw_line(f + Vector2(0.0, -12.0 * s), head + Vector2(0.0, 16.0 * s), Color("141922"), 5.0 * s)
	ci.draw_line(f + Vector2(-1.5 * s, -12.0 * s), head + Vector2(-1.5 * s, 16.0 * s), Color(0.5, 0.58, 0.7, 0.28), 1.2)
	var body := Rect2(head + Vector2(-12.0 * s, -15.0 * s), Vector2(24.0 * s, 30.0 * s))
	ci.draw_rect(body.grow(2.5 * s), Color(VoidTokens.OUTLINE, 0.95), true)
	var top_c := VoidTokens.LANTERN_AMBER.lightened(0.4)
	var bot_c := VoidTokens.LANTERN_AMBER.darkened(0.3)
	ci.draw_polygon(PackedVector2Array([body.position, Vector2(body.end.x, body.position.y), body.end, Vector2(body.position.x, body.end.y)]), PackedColorArray([top_c, top_c, bot_c, bot_c]))
	ci.draw_line(Vector2(head.x, body.position.y), Vector2(head.x, body.end.y), Color(VoidTokens.OUTLINE, 0.6), 1.4 * s)
	ci.draw_circle(head, 6.0 * s, Color(1.0, 0.92, 0.65, 0.9))
	ci.draw_colored_polygon(PackedVector2Array([head + Vector2(-17.0 * s, -15.0 * s), head + Vector2(17.0 * s, -15.0 * s), head + Vector2(9.0 * s, -25.0 * s), head + Vector2(-9.0 * s, -25.0 * s)]), Color("1d242f"))
	ci.draw_arc(head + Vector2(0.0, -29.0 * s), 4.5 * s, PI, TAU, 8, Color("1d242f"), 2.0 * s)
	ci.draw_colored_polygon(PackedVector2Array([head + Vector2(-13.0 * s, 15.0 * s), head + Vector2(13.0 * s, 15.0 * s), head + Vector2(8.0 * s, 21.0 * s), head + Vector2(-8.0 * s, 21.0 * s)]), Color("1d242f"))


static func _draw_crystal(ci: CanvasItem, p: EnvironmentLayout.Prop, low: bool) -> void:
	var r := RandomNumberGenerator.new()
	r.seed = p.seed_value
	var f := p.foot
	var big := p.height
	_shadow(ci, f + Vector2(0.0, 2.0), big * 1.2, 0.6)
	var count: int = 3 if low else 3 + r.randi() % 3
	var mid := (count - 1) / 2
	for pass_index: int in range(2):
		for i: int in range(count):
			if (i == mid) != (pass_index == 1):
				continue
			var hh := big if i == mid else big * r.randf_range(0.45, 0.78)
			var ww := hh * r.randf_range(0.27, 0.36)
			var off := (float(i) - float(count - 1) * 0.5) * big * 0.27 + r.randf_range(-3.0, 3.0)
			var tilt := off / big * 0.5 + r.randf_range(-0.08, 0.08)
			_shard(ci, f + Vector2(off, r.randf_range(-2.0, 3.0)), hh, ww, tilt)
	for i: int in range(2 if low else 4):
		var q := f + Vector2(r.randf_range(-big * 0.5, big * 0.5), r.randf_range(0.0, 6.0))
		var s := r.randf_range(4.0, 9.0)
		ci.draw_colored_polygon(PackedVector2Array([q + Vector2(-s, 0), q + Vector2(-s * 0.2, -s * 0.8), q + Vector2(s, -s * 0.1), q + Vector2(s * 0.8, s * 0.4)]), VoidTokens.STONE_FLOOR_LIGHT.darkened(0.15))


static func _shard(ci: CanvasItem, origin: Vector2, hh: float, ww: float, tilt: float) -> void:
	var xf := Transform2D(tilt, origin)
	var v := VoidTokens.CRYSTAL_VIOLET
	var d := VoidTokens.CRYSTAL_DEEP
	var bl := xf * Vector2(-ww * 0.5, 0.0)
	var ml := xf * Vector2(-ww * 0.52, -hh * 0.7)
	var tip := xf * Vector2(ww * 0.05, -hh)
	var mr := xf * Vector2(ww * 0.5, -hh * 0.7)
	var br := xf * Vector2(ww * 0.42, 0.0)
	var bm := xf * Vector2(ww * 0.08, 0.0)
	ci.draw_polygon(PackedVector2Array([bl, ml, tip, bm]), PackedColorArray([d.lerp(v, 0.4), v.lightened(0.1), v.lightened(0.45), v.lerp(d, 0.5)]))
	ci.draw_polygon(PackedVector2Array([bm, tip, mr, br]), PackedColorArray([d, v.lerp(d, 0.5), d.lerp(v, 0.3), d.darkened(0.2)]))
	ci.draw_polyline(PackedVector2Array([bl, ml, tip, mr, br, bl]), Color(VoidTokens.OUTLINE, 0.8), 1.6)
	ci.draw_line(ml, tip, Color(v.lightened(0.65), 0.8), 1.4)


static func _blade(ci: CanvasItem, base: Vector2, angle: float, length: float, width: float, c_base: Color, c_mid: Color, c_tip: Color) -> void:
	var dir := Vector2(sin(angle), -cos(angle))
	var perp := Vector2(cos(angle), sin(angle))
	var curve := perp * length * 0.12 * signf(angle)
	var pts := PackedVector2Array([
		base - perp * width * 0.5,
		base + dir * length * 0.45 - perp * width * 0.62 + curve * 0.4,
		base + dir * length + curve,
		base + dir * length * 0.45 + perp * width * 0.62 + curve * 0.4,
		base + perp * width * 0.5])
	ci.draw_polygon(pts, PackedColorArray([c_base, c_mid, c_tip, c_mid, c_base]))


static func _draw_foliage(ci: CanvasItem, p: EnvironmentLayout.Prop, low: bool) -> void:
	var r := RandomNumberGenerator.new()
	r.seed = p.seed_value
	var f := p.foot
	var rad := p.size
	_shadow(ci, f + Vector2(0.0, 2.0), rad * 2.0, 0.6)
	var n: int = 6 if low else 11
	for pass_index: int in range(2):
		for i: int in range(n):
			if (i % 2 == 0) != (pass_index == 0):
				continue
			var t := float(i) / float(n - 1)
			var a := lerpf(-1.15, 1.15, t) + r.randf_range(-0.12, 0.12)
			var len := rad * r.randf_range(0.8, 1.3) * (1.0 - 0.3 * absf(a) / 1.15)
			var k := 0.6 if pass_index == 0 else 1.0
			var deep := VoidTokens.FOLIAGE_DEEP.darkened(0.2 if pass_index == 0 else 0.0)
			var body := VoidTokens.FOLIAGE_RED.darkened(0.35 if pass_index == 0 else 0.0)
			_blade(ci, f + Vector2(r.randf_range(-rad * 0.2, rad * 0.2), 0.0), a, len, rad * 0.3, deep, _shade(body, k + 0.1), body.lightened(0.15))
	if not low:
		for i: int in range(3):
			var q := f + Vector2(r.randf_range(-rad * 0.6, rad * 0.6), -rad * r.randf_range(0.2, 0.8))
			ci.draw_circle(q, 1.8, Color(VoidTokens.FOLIAGE_RED.lightened(0.45), 0.8))


static func _draw_blades(ci: CanvasItem, p: EnvironmentLayout.Prop, low: bool) -> void:
	var r := RandomNumberGenerator.new()
	r.seed = p.seed_value
	var n: int = 4 if low else 8
	var base_col := VoidTokens.FOLIAGE_DEEP.darkened(0.6)
	for i: int in range(n):
		var a := lerpf(-0.7, 0.7, float(i) / float(n - 1)) + r.randf_range(-0.1, 0.1)
		var len := p.height * r.randf_range(0.55, 1.0)
		var at := p.foot + Vector2(r.randf_range(-p.size * 0.6, p.size * 0.6), 0.0)
		var c := Color(base_col, 0.5)
		_blade(ci, at, a, len, p.size * 0.32, c, c, Color(base_col.lightened(0.1), 0.28))
