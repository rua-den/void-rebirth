extends RefCounted
## Presentation dressing seeded from the arena layout. Props stay outside the playfield.

static func apply(layout: EnvironmentLayout, rng: RandomNumberGenerator, canopy: bool) -> void:
	var b := layout.bounds
	var half := b.size * 0.5
	var center := b.get_center()
	layout.mortar_color = Color("262a30") if canopy else Color("171726")
	layout.ring_color = Color("a39692") if canopy else Color("9482bd")
	var stone_tint := Color("43464a") if canopy else Color("332d43")
	for stone: EnvironmentLayout.Stone in layout.stones:
		for i in stone.cols.size():
			stone.cols[i] = stone.cols[i].lerp(stone_tint, 0.84)
	layout.cracks_hi.clear()
	for i in (10 if layout.low else 18):
		var side := -1.0 if i % 2 == 0 else 1.0
		var x := side * half.x * rng.randf_range(0.15, 1.24)
		var y := -half.y - rng.randf_range(24.0, 142.0)
		if i % 3 == 0:
			x = side * (half.x + rng.randf_range(36.0, 170.0))
			y = half.y * rng.randf_range(-0.45, 0.85)
		var at := center + Vector2(x, y)
		if canopy:
			var trunk := layout._add_prop(EnvironmentLayout.Kind.DEAD_TREE, at,
				rng.randf_range(13.0, 24.0), rng.randf_range(130.0, 238.0))
			trunk.tint = Color("d0ccc1").darkened(rng.randf_range(0.0, 0.31))
		else:
			layout._add_prop(EnvironmentLayout.Kind.FLOATING_SHARD, at,
				rng.randf_range(16.0, 43.0), rng.randf_range(28.0, 96.0))
	if not canopy:
		for i in (7 if layout.low else 12):
			var at := Vector2(b.position.x + b.size.x * (i + 0.5) / (7 if layout.low else 12),
				b.position.y - rng.randf_range(12.0, 22.0))
			var end := at + Vector2(rng.randf_range(20.0, 72.0), rng.randf_range(-74.0, -35.0))
			var joint := at.lerp(end, 0.45) + Vector2(-10, 6)
			var fracture := EnvironmentLayout.FloorDecal.new()
			fracture.polys = [PackedVector2Array([at, joint, end, joint + Vector2(6, 2)])]
			fracture.colors = [Color("67548c")]
			layout.decals.append(fracture)


static func draw_shard(canvas: CanvasItem, at: Vector2, width: float, height: float, depth: float) -> void:
	var l := at + Vector2(-width, -height * 0.63)
	var t := at + Vector2(-width * 0.4, -height)
	var r := at + Vector2(width * 0.9, -height * 0.72)
	var b := at + Vector2(width * 0.2, -height * 0.22)
	var seam := at + Vector2(-width * 0.08, -height * 0.64)
	canvas.draw_colored_polygon(PackedVector2Array([l, t, r, b]), Color("212033").lightened(depth))
	canvas.draw_colored_polygon(PackedVector2Array([t, r, seam, l]), Color("514366").lightened(depth))
	canvas.draw_line(t, seam, Color("9174ad"), 1.5, true)
	canvas.draw_line(seam, b, Color("aa80cc"), 1.6, true)


static func draw_petals(canvas: CanvasItem, bounds: Rect2, time: float) -> void:
	for i in 24:
		var x := fposmod(i * 0.618 + time * 0.015, 1.0)
		var y := fposmod(i * 0.377 + time * (0.024 + 0.008 * (i % 4)), 1.0)
		var p := bounds.position + bounds.size * Vector2(x, y)
		var side := 2.8 * sin(i * 0.63 + time * 1.6)
		var leaf := PackedVector2Array([p + Vector2(-2, -1), p + Vector2(side, -3),
			p + Vector2(3, 2), p + Vector2(-side, 3)])
		canvas.draw_colored_polygon(leaf, Color("c69ca860"))
