extends RefCounted
## Per-area dressing of the one arena scene: floor tint, props, lights and ambience. Bounds,
## spawn edges and the occlusion rule are those of EnvironmentLayout; Area 01 is never touched.

const MARSH: StringName = &"area_02"
const QUARRY: StringName = &"area_03"
const CINDER: StringName = &"area_04"
const ABBEY: StringName = &"area_05"
const AbbeyDressing := preload("res://game/presentation/environment/abbey_dressing.gd")
const RUST: StringName = &"area_06"
const RustDressing := preload("res://game/presentation/environment/rust_dressing.gd")
const CANOPY: StringName = &"area_07"
const THRESHOLD: StringName = &"area_08"
const FrontierDressing := preload("res://game/presentation/environment/frontier_dressing.gd")
const THEMED := [MARSH, QUARRY, CINDER, ABBEY, RUST, CANOPY, THRESHOLD]
static var _names: Dictionary = {}


static func has_theme(area_id: StringName) -> bool:
	return area_id in THEMED


## The catalog owns the names; it is built once.
static func display_name(area_id: StringName) -> String:
	if not has_theme(area_id):
		return ""
	if _names.is_empty():
		var catalog := AreaCatalog.production()
		for id: StringName in THEMED:
			_names[id] = catalog.find(id).display_name
	return _names[area_id]


static func apply(layout: EnvironmentLayout, area_id: StringName) -> void:
	if layout.is_empty() or not has_theme(area_id):
		return
	layout.props.clear()
	layout.front_props.clear()
	layout.glows.clear()
	layout.decals.clear()
	layout.stains.clear()
	var rng := RandomNumberGenerator.new()
	rng.seed = layout.seed_value * 131 + hash(String(area_id))
	if area_id in [CANOPY, THRESHOLD]:
		FrontierDressing.apply(layout, rng, area_id == CANOPY)
	elif area_id == RUST:
		RustDressing.apply(layout, rng)
	elif area_id == ABBEY:
		AbbeyDressing.apply(layout, rng)
	elif area_id == CINDER:
		_cinder(layout, rng)
	elif area_id == MARSH:
		_marsh(layout, rng)
	else:
		_quarry(layout, rng)
	EnvironmentDepth.sort_props(layout.props)
	EnvironmentDepth.sort_props(layout.front_props)
	_clip_stones(layout)


## The vignette covers the ground rect only, so stones reaching past it stayed lit as bright wall
## strips beside the arena. Cut them at the ground edge.
static func _clip_stones(layout: EnvironmentLayout) -> void:
	var ground := layout.ground
	var kept: Array[EnvironmentLayout.Stone] = []
	for stone: EnvironmentLayout.Stone in layout.stones:
		var pts := stone.pts.duplicate()
		var box := Rect2()
		for i: int in pts.size():
			pts[i] = pts[i].clamp(ground.position, ground.end)
			box = Rect2(pts[i], Vector2.ZERO) if i == 0 else box.expand(pts[i])
		if box.size.x >= 2.0 and box.size.y >= 2.0:
			stone.pts = pts
			kept.append(stone)
	layout.stones = kept


static func _tint_stones(layout: EnvironmentLayout, to: Color, amount: float, chip_to: Color) -> void:
	for stone: EnvironmentLayout.Stone in layout.stones:
		for i: int in stone.cols.size():
			stone.cols[i] = stone.cols[i].lerp(to, amount)
	for chip: EnvironmentLayout.FloorDecal in layout.chips:
		for i: int in chip.colors.size():
			if i > 0:
				chip.colors[i] = chip.colors[i].lerp(chip_to, 0.7)


static func _blob(rng: RandomNumberGenerator, center: Vector2, rx: float, ry: float, n: int) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i: int in n:
		var angle: float = TAU * i / n
		out.append(center + Vector2(cos(angle) * rx, sin(angle) * ry) * rng.randf_range(0.82, 1.14))
	return out


static func _decal(layout: EnvironmentLayout, polys: Array[PackedVector2Array], colors: Array[Color], outline: PackedVector2Array) -> void:
	var decal := EnvironmentLayout.FloorDecal.new()
	decal.polys = polys
	decal.colors = colors
	decal.outline = outline
	layout.decals.append(decal)


static func _light(layout: EnvironmentLayout, rng: RandomNumberGenerator, kind: int, at: Vector2, radii: Vector2, color: Color) -> void:
	var glow := EnvironmentLayout.Glow.new()
	glow.kind = kind
	glow.pos = at
	glow.radii = radii
	glow.color = color
	glow.phase = rng.randf()
	glow.flicker = 0.18
	layout.glows.append(glow)


static func _marsh(layout: EnvironmentLayout, rng: RandomNumberGenerator) -> void:
	var b := layout.bounds
	var c := b.get_center()
	var half := b.size * 0.5
	layout.mortar_color = Color("0c1a15")
	layout.ring_color = Color("8fc46a")
	_tint_stones(layout, Color("1b332a"), 0.72, Color("3d5a34"))
	# Standing water and lily pads: flat, kept off the centre so actors stay readable.
	for spot: Vector3 in [Vector3(-0.72, -0.55, 120), Vector3(0.66, -0.36, 92), Vector3(-0.5, 0.62, 100),
			Vector3(0.78, 0.6, 130), Vector3(0.14, -0.78, 74), Vector3(-0.9, 0.1, 80), Vector3(0.3, 0.8, 70),
			Vector3(-1.34, -0.4, 130), Vector3(1.36, 0.1, 140)]:
		var at := c + Vector2(spot.x * half.x, spot.y * half.y)
		var rim := _blob(rng, at, spot.z, spot.z * 0.46, 16)
		var outline := rim.duplicate()
		outline.append(rim[0])
		var polys: Array[PackedVector2Array] = [rim, _blob(rng, at + Vector2(4, 3), spot.z * 0.66, spot.z * 0.28, 12)]
		var colors: Array[Color] = [Color(0.07, 0.19, 0.17, 0.95), Color(0.03, 0.1, 0.11, 0.95)]
		for i: int in 3:
			var pad := at + Vector2(rng.randf_range(-0.6, 0.6) * spot.z, rng.randf_range(-0.25, 0.25) * spot.z)
			polys.append(_blob(rng, pad, 11.0, 6.0, 8))
			colors.append(Color(0.24, 0.4, 0.18, 0.95))
		_decal(layout, polys, colors, outline)
	var top := b.position.y
	var bottom := b.end.y
	for sx: float in [-1.0, 1.0]:
		var jitter := Vector2(rng.randf_range(-20, 20), rng.randf_range(-8, 8))
		layout._add_prop(EnvironmentLayout.Kind.DEAD_TREE, Vector2(c.x + sx * half.x * 0.62, top - 20) + jitter, 30.0, 170.0)
		layout._add_prop(EnvironmentLayout.Kind.DEAD_TREE, Vector2(c.x + sx * (half.x + 150), c.y - half.y * 0.2) + jitter, 34.0, 190.0)
		layout._add_prop(EnvironmentLayout.Kind.DEAD_TREE, Vector2(c.x + sx * (half.x + 70), c.y + half.y * 0.75) + jitter, 26.0, 130.0)
		# Clumps with open gaps, never an even fence.
		for x: float in [0.1, 0.17, 0.47, 0.82, 0.9, 0.95]:
			layout._add_prop(EnvironmentLayout.Kind.REEDS, Vector2(c.x + sx * half.x * x, top - 8) + Vector2(rng.randf_range(-18, 18), rng.randf_range(-22, 6)), rng.randf_range(20, 40), rng.randf_range(38, 86))
		for x: float in [0.22, 0.31, 0.74, 1.0]:
			layout._add_prop(EnvironmentLayout.Kind.REEDS, Vector2(c.x + sx * half.x * x, bottom + rng.randf_range(44, 92)), rng.randf_range(20, 36), rng.randf_range(32, 58))
		for y: float in [-0.9, -0.72, 0.05, 0.42, 0.52]:
			layout._add_prop(EnvironmentLayout.Kind.REEDS, Vector2(c.x + sx * (half.x + rng.randf_range(24, 70)), c.y + half.y * y), rng.randf_range(20, 36), rng.randf_range(38, 76))
	# Green fog banks over the floor and will-o-wisps around it.
	for spot: Vector3 in [Vector3(-0.75, -0.3, 360), Vector3(0.6, 0.45, 420), Vector3(0.1, -0.85, 300), Vector3(-0.35, 0.8, 320), Vector3(1.1, -0.5, 300)]:
		_light(layout, rng, EnvironmentLayout.GlowKind.CRYSTAL_POOL, c + Vector2(spot.x * half.x, spot.y * half.y),
			Vector2(spot.z, spot.z * 0.46), Color(0.3, 0.75, 0.42, 0.11))
	for spot: Vector2 in [Vector2(-1.1, -0.62), Vector2(1.12, -0.75), Vector2(-1.18, 0.5), Vector2(1.16, 0.42), Vector2(-0.3, -1.14), Vector2(0.45, 1.2)]:
		var at := c + spot * half
		_light(layout, rng, EnvironmentLayout.GlowKind.LANTERN_HALO, at, Vector2(95, 95), Color(0.55, 1.0, 0.5, 0.3))
		_light(layout, rng, EnvironmentLayout.GlowKind.LANTERN_CORE, at, Vector2(16, 16), Color(0.85, 1.0, 0.7, 0.85))
	var x: float = layout.ground.position.x + 60.0
	while x < layout.ground.end.x:
		var blades: EnvironmentLayout.Prop = layout._add_prop(EnvironmentLayout.Kind.BLADES, Vector2(x, layout.ground.end.y + 8), rng.randf_range(50, 80), rng.randf_range(100, 160), EnvironmentLayout.Layer.FRONT)
		if blades != null:
			blades.tint = Color("14241a")
		x += 190.0 * rng.randf_range(0.8, 1.2)


static func _quarry(layout: EnvironmentLayout, rng: RandomNumberGenerator) -> void:
	var b := layout.bounds
	var c := b.get_center()
	var half := b.size * 0.5
	layout.mortar_color = Color("221e19")
	layout.ring_color = Color("d8c597")
	_tint_stones(layout, Color("575044"), 0.7, Color("b9ae93"))
	layout.cracks_hi.clear()
	# Saw cuts where blocks were lifted out of the pit floor: walls seen into the hole, a sawn
	# back face and a lit front lip.
	for spot: Vector3 in [Vector3(-0.66, -0.4, 150), Vector3(0.55, -0.55, 120), Vector3(0.68, 0.42, 160), Vector3(-0.55, 0.55, 130)]:
		var at := c + Vector2(spot.x * half.x, spot.y * half.y)
		var w: float = spot.z * 0.5
		var h: float = spot.z * 0.26
		var a := at + Vector2(-w, -h)
		var b0 := at + Vector2(w, -h)
		var cc := at + Vector2(w, h)
		var d := at + Vector2(-w, h)
		# Floor of the cut, lower than the rim.
		var fa := a + Vector2(11, 26)
		var fb := b0 + Vector2(-11, 26)
		var fc := cc + Vector2(-5, -3)
		var fd := d + Vector2(5, -3)
		var polys: Array[PackedVector2Array] = [PackedVector2Array([a, b0, fb, fa]), PackedVector2Array([a, fa, fd, d]),
			PackedVector2Array([fb, b0, cc, fc]), PackedVector2Array([fa, fb, fc, fd]), PackedVector2Array([d, fd, fc, cc]),
			PackedVector2Array([d + Vector2(-3, 0), cc + Vector2(3, 0), cc + Vector2(1, 6), d + Vector2(-1, 6)]),
			PackedVector2Array([fa, fb, fb + Vector2(-3, 9), fa + Vector2(3, 9)])]
		var colors: Array[Color] = [Color(0.36, 0.32, 0.26), Color(0.25, 0.22, 0.18), Color(0.13, 0.11, 0.09),
			Color(0.09, 0.08, 0.07), Color(0.18, 0.16, 0.13), Color(0.62, 0.57, 0.47), Color(0.03, 0.02, 0.02, 0.7)]
		var grooves: int = int(w / 14.0)
		for i: int in range(1, grooves):
			var t := float(i) / grooves
			var top := a.lerp(b0, t)
			var low := fa.lerp(fb, t)
			polys.append(PackedVector2Array([top, top + Vector2(2.2, 0), low + Vector2(2.2, 0), low]))
			colors.append(Color(0.14, 0.12, 0.1, 0.8))
		for i: int in 7:
			var side := -1.0 if i % 2 == 0 else 1.0
			polys.append(_blob(rng, at + Vector2(side * (w + rng.randf_range(4, 18)), rng.randf_range(-h, h + 8.0)), rng.randf_range(4, 9), rng.randf_range(3, 6), 6))
			colors.append(Color(0.52, 0.48, 0.4, 0.9))
		var outline := PackedVector2Array([a, b0, cc, d, a])
		_decal(layout, polys, colors, outline)
	# Half-buried ribcages: curved ribs standing out of a low spine.
	for spot: Vector3 in [Vector3(-0.34, -0.74, 1.0), Vector3(0.84, -0.04, 0.85), Vector3(-0.82, 0.24, 1.15), Vector3(0.24, 0.76, 0.9)]:
		var at := c + Vector2(spot.x * half.x, spot.y * half.y)
		var k: float = spot.z
		var polys: Array[PackedVector2Array] = [PackedVector2Array([at + Vector2(-48, 0) * k, at + Vector2(62, -5) * k,
			at + Vector2(74, 2) * k, at + Vector2(62, 8) * k, at + Vector2(-48, 9) * k])]
		var colors: Array[Color] = [Color(0.13, 0.11, 0.09, 0.55)]
		for i: int in 4:
			var reach: float = (58.0 - absf(i - 1.0) * 9.0) * k
			var root := at + Vector2(-38.0 + i * 27.0, -i * 1.5) * k
			polys.append(PackedVector2Array([root + Vector2(-5, 2) * k, root + Vector2(-7.0 * k, -reach * 0.66),
				root + Vector2(5.0 * k, -reach), root + Vector2(27.0 * k, -reach * 0.72), root + Vector2(6.0 * k, -reach + 8.0 * k),
				root + Vector2(1.5 * k, -reach * 0.56), root + Vector2(5, 2) * k]))
			colors.append(Color(0.66, 0.61, 0.5, 0.88))
		for i: int in 6:
			polys.append(_blob(rng, at + Vector2(-44.0 + i * 20.0, 3.0 - i) * k, 7.0 * k, 4.5 * k, 7))
			colors.append(Color(0.56, 0.52, 0.43, 0.9))
		_decal(layout, polys, colors, PackedVector2Array())
	var top := b.position.y
	var bottom := b.end.y
	for sx: float in [-1.0, 1.0]:
		var jitter := Vector2(rng.randf_range(-18, 18), rng.randf_range(-8, 8))
		layout._add_prop(EnvironmentLayout.Kind.SCAFFOLD, Vector2(c.x + sx * half.x * 0.64, top - 18) + jitter, 74.0, 165.0)
		layout._add_prop(EnvironmentLayout.Kind.SCAFFOLD, Vector2(c.x + sx * (half.x + 130), c.y + half.y * 0.2) + jitter, 70.0, 150.0)
		for spot: Vector2 in [Vector2(0.2, -1.0), Vector2(0.9, -1.0), Vector2(1.0, -0.55), Vector2(1.0, 0.7)]:
			var at := Vector2(c.x + sx * half.x * spot.x, c.y + half.y * spot.y)
			at += Vector2(sx * 40.0 if absf(spot.x) >= 1.0 else 0.0, -18.0 if spot.y <= -1.0 else 0.0)
			layout._add_prop(EnvironmentLayout.Kind.BLOCKS, at + jitter * 0.5, rng.randf_range(42, 60), 0.0)
		for i: int in 3:
			layout._add_prop(EnvironmentLayout.Kind.BLOCKS, Vector2(c.x + sx * half.x * (0.18 + 0.34 * i), bottom + 60) + jitter, rng.randf_range(32, 46), 0.0)
		layout._add_prop(EnvironmentLayout.Kind.LANTERN, Vector2(c.x + sx * half.x * 0.4, top - 20), 1.0, 0.0)
		layout._add_prop(EnvironmentLayout.Kind.LANTERN, Vector2(c.x + sx * (half.x + 36), c.y - half.y * 0.3), 1.0, 0.0)
	# Pale stone dust in the air.
	for spot: Vector3 in [Vector3(-0.6, -0.65, 340), Vector3(0.75, 0.35, 380), Vector3(0.0, 0.9, 300)]:
		_light(layout, rng, EnvironmentLayout.GlowKind.CRYSTAL_POOL, c + Vector2(spot.x * half.x, spot.y * half.y),
			Vector2(spot.z, spot.z * 0.45), Color(1.0, 0.86, 0.6, 0.06))


## Branching, dim lava seams around the edge. No gameplay collision or targeting.
static func _cinder(layout: EnvironmentLayout, rng: RandomNumberGenerator) -> void:
	var b := layout.bounds
	var c := b.get_center()
	var half := b.size * 0.5
	layout.mortar_color = Color("30282f")
	layout.ring_color = Color("f09b55")
	# Wind-laid ash, not the stock ruins' rectangular paving. All detail is cached and flat.
	layout.stones.clear()
	layout.chips.clear()
	layout.cracks_main.clear()
	layout.cracks_fine.clear()
	layout.cracks_hi.clear()
	_ash_beds(layout, rng)
	for side: float in [-1.0, 1.0]:
		for i: int in 5:
			var at := c + half * Vector2(side * rng.randf_range(0.66, 0.96), -0.85 + 0.4 * i)
			_light(layout, rng, EnvironmentLayout.GlowKind.CRYSTAL_POOL, at,
				Vector2(144, 72), Color(1.0, 0.23, 0.04, 0.18))
			for j: int in 6:
				var next := at + Vector2(-side * rng.randf_range(11, 31), rng.randf_range(-17, 17))
				var n := (next - at).orthogonal().normalized()
				var polys: Array[PackedVector2Array] = []
				for w: float in [6.0, 2.6, 0.9]:
					var edge := n * w
					polys.append(PackedVector2Array([at - edge, next - edge * 0.6, next + edge * 0.6, at + edge]))
				_decal(layout, polys, [Color("21121b"), Color("8c3223"), Color("f78739")], PackedVector2Array())
				at = next
			var rim := c + Vector2(side * (half.x + 44), half.y * (i - 2) * 0.42)
			layout._add_prop(EnvironmentLayout.Kind.BLOCKS, rim, 48.0, 0.0)
		for i: int in 4:
			var ridge := c + Vector2(side * half.x * (0.12 + 0.24 * i), -half.y - 24)
			var tree := layout._add_prop(EnvironmentLayout.Kind.DEAD_TREE, ridge, 26.0, rng.randf_range(115, 165))
			tree.tint = Color("483846")
			layout._add_prop(EnvironmentLayout.Kind.BLOCKS, Vector2(ridge.x, b.end.y + 55), 42.0, 0.0)


## Broad low-contrast banks and narrow wind streaks. The center stays quieter than threats.
static func _ash_beds(layout: EnvironmentLayout, rng: RandomNumberGenerator) -> void:
	var g := layout.ground
	var beds := 12 if layout.low else 20
	for i: int in beds:
		var y := g.position.y + g.size.y * float(i + 1) / (beds + 1)
		var ridge := PackedVector2Array()
		var base := PackedVector2Array()
		var phase := rng.randf_range(0, 6.28)
		for j: int in 13:
			var x := g.position.x + g.size.x * j / 12.0
			var crest := y + sin(j * 0.69 + phase) * 14.0 + sin(j * 1.63 + phase) * 3.0
			ridge.append(Vector2(x, crest))
			base.append(Vector2(x, crest + 13.0 + 7.0 * cos(j * 0.58 + phase)))
		base.reverse()
		ridge.append_array(base)
		_decal(layout, [ridge], [Color(0.48, 0.40, 0.44, 0.065)], PackedVector2Array())
	for i: int in (30 if layout.low else 64):
		var p := g.position + Vector2(rng.randf(), rng.randf()) * g.size
		var d := Vector2(rng.randf_range(18, 72), rng.randf_range(-12, -2))
		var w := rng.randf_range(1.0, 3.2)
		var streak := PackedVector2Array([p - d, p + Vector2(0, -w), p + d,
			p + Vector2(0, w)])
		_decal(layout, [streak], [Color(0.60, 0.50, 0.52, 0.07)], PackedVector2Array())


static func draw_embers(canvas: CanvasItem, bounds: Rect2, time: float) -> void:
	for i: int in 40:
		var x := fposmod(i * 0.618 + time * 0.024, 1.0)
		var y := fposmod(i * 0.377 + time * (0.09 + 0.017 * (i % 5)), 1.0)
		var at := bounds.position + bounds.size * Vector2(x, y)
		canvas.draw_line(at, at + Vector2(1, 3 + i % 4), Color(1, 0.55, 0.2, 0.52), 1.3, true)
