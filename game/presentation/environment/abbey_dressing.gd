extends RefCounted
## Painted flooded nave: water is scenery. It never applies healing, slow, or damage.
## Decorative crescents are open, short and desaturated; hostile volumes keep the
## simulation's closed yellow boundary. Props use the existing occlusion-aware layout.

static func apply(layout: EnvironmentLayout, rng: RandomNumberGenerator) -> void:
	var g := layout.ground
	var play := layout.bounds
	var center := play.get_center()
	layout.mortar_color = Color("102735")
	layout.ring_color = Color("628a95")
	layout.cracks_main.clear()
	layout.cracks_fine.clear()
	layout.cracks_hi.clear()
	layout.chips.clear()
	for stone: EnvironmentLayout.Stone in layout.stones:
		for i: int in stone.cols.size():
			stone.cols[i] = stone.cols[i].lerp(Color("264856"), 0.70)
		stone.bevel = not layout.low
	# Three long flagstone aisles divided by channels; staggered inlay echoes a church nave.
	for side: float in [-1.0, 1.0]:
		var cx := center.x + side * play.size.x * 0.29
		var channel := Rect2(cx - 45, g.position.y, 90, g.size.y)
		_rect(layout, channel, Color("102c3a"))
		_rect(layout, Rect2(channel.position - Vector2(3, 0), Vector2(3, g.size.y)), Color("52727c"))
		_rect(layout, Rect2(Vector2(channel.end.x, g.position.y), Vector2(3, g.size.y)), Color("314c58"))
		# Broken reflections of the high windows: broad silver-blue light on the water
		# splits at transverse seams. Never draw a closed outline that looks like a hit area.
		for band: int in 5:
			var at := Vector2(cx, g.position.y + (band + 0.52) * g.size.y / 5.0)
			for strip: int in (5 if layout.low else 9):
				var offset := (strip - 4) * 7.0
				var spread := (0.35 + 0.65 * (1.0 - minf(1.0, absf(offset) / 38.0))) * 26.0
				var shift := sin(band * 2.1 + strip) * 5.0
				_poly(layout, PackedVector2Array([at + Vector2(-spread + shift, offset), at + Vector2(spread + shift, offset - 2), at + Vector2(spread * 0.64 + shift, offset + 2), at + Vector2(-spread * 0.78 + shift, offset + 4)]), Color(0.34, 0.64, 0.71, 0.24))
		for i: int in 14:
			var y := g.position.y + (i + 0.3) * g.size.y / 14.0
			var j := rng.randf_range(-8, 8)
			_poly(layout, PackedVector2Array([Vector2(cx - 38, y), Vector2(cx + 25, y + j),
				Vector2(cx + 35, y + j + 2), Vector2(cx - 30, y + 2)]), Color("486573"))
		for y_factor: float in [0.02, 0.45, 0.86]:
			var foot := Vector2(center.x + side * (play.size.x * 0.5 + 22), play.position.y + play.size.y * y_factor)
			layout._add_prop(EnvironmentLayout.Kind.BELL_ARCH, foot, 83.0, 158.0)
	# Reflections are deliberately fragmented with horizontal seams like moving water.
	for k: int in (10 if layout.low else 20):
		var at := Vector2(rng.randf_range(g.position.x + 28, g.end.x - 28), rng.randf_range(g.position.y + 12, g.end.y - 50))
		for j: int in 3:
			var w := 7 + j * 3
			var y := at.y + j * 6
			_poly(layout, PackedVector2Array([Vector2(at.x-w,y),Vector2(at.x+w,y+1),
				Vector2(at.x+w-3,y+3),Vector2(at.x-w+2,y+3)]), Color(0.48,0.59,0.53,0.22))
	for k: int in 7:
		var foot := Vector2(play.position.x + (k + 0.5) * play.size.x / 7.0, play.position.y - 6)
		layout._add_prop(EnvironmentLayout.Kind.BELL_ARCH, foot, 53.0 + 4*(k%2), 104.0 + 12*(k%3))


static func _poly(layout: EnvironmentLayout, points: PackedVector2Array, color: Color) -> void:
	var d := EnvironmentLayout.FloorDecal.new()
	d.polys.append(points)
	d.colors.append(color)
	layout.decals.append(d)


static func _rect(layout: EnvironmentLayout, r: Rect2, color: Color) -> void:
	_poly(layout, PackedVector2Array([r.position,Vector2(r.end.x,r.position.y),r.end,Vector2(r.position.x,r.end.y)]),color)


## Battered stone piers, pointed window, recess and bell. The silhouette and
## all masonry fit the certified prop rectangle; the static floor owns reflections.
static func draw_arch(ci: CanvasItem, f: Vector2, w: float, h: float) -> void:
	var night := Color("102633")
	var slate := Color("3d5662")
	var edge := Color("809598")
	var crown := f - Vector2(0, h)
	var spring := f - Vector2(0, h * 0.56)
	var aperture := PackedVector2Array([f + Vector2(-w * 0.43, 0), spring + Vector2(-w * 0.41, -h * 0.08),
		crown + Vector2(-w * 0.25, h * 0.12), crown, crown + Vector2(w * 0.25, h * 0.12),
		spring + Vector2(w * 0.41, -h * 0.08), f + Vector2(w * 0.43, 0)])
	ci.draw_colored_polygon(aperture, night)
	for side: float in [-1.0, 1.0]:
		var x := side * w * 0.41
		var foot := f + Vector2(x, 0)
		var joints := PackedVector2Array([foot, spring + Vector2(x, 0), crown + Vector2(side * w * 0.34, h * 0.27),
			crown + Vector2(side * w * 0.17, h * 0.12), crown])
		ci.draw_polyline(joints, Color("182e3d"), w * 0.20, true)
		ci.draw_polyline(joints, slate, w * 0.13, true)
		ci.draw_polyline(joints, edge, 1.8, true)
		ci.draw_rect(Rect2(foot - Vector2(w * 0.15, 7), Vector2(w * 0.30, 7)), Color("536970"))
		ci.draw_rect(Rect2(foot - Vector2(w * 0.105, 12), Vector2(w * 0.21, 5)), edge)
		for j: int in 3:
			var y := h * (0.17 + j * 0.18)
			ci.draw_line(foot - Vector2(w * 0.07, y), foot + Vector2(w * 0.07, -y - 1), night, 2.1, true)
		var inset := x * 0.62
		var sill := f - Vector2(0, h * 0.18)
		ci.draw_line(sill + Vector2(inset, 0), spring + Vector2(inset, h * 0.04), Color("456675"), 2.5, true)
		ci.draw_line(spring + Vector2(inset, h * 0.04), crown + Vector2(0, h * 0.23), Color("456675"), 2.5, true)
	var p := crown + Vector2(0, h * 0.33)
	ci.draw_line(crown + Vector2(0, h * 0.07), p, Color("9f9474"), 2.5, true)
	ci.draw_colored_polygon(PackedVector2Array([p + Vector2(-w * 0.07, 0), p + Vector2(w * 0.07, 0),
		p + Vector2(w * 0.13, h * 0.06), p + Vector2(w * 0.15, h * 0.19), p + Vector2(w * 0.24, h * 0.23),
		p + Vector2(w * 0.22, h * 0.25), p + Vector2(-w * 0.22, h * 0.25), p + Vector2(-w * 0.24, h * 0.23),
		p + Vector2(-w * 0.14, h * 0.18), p + Vector2(-w * 0.12, h * 0.06)]), Color("9c865f"))
	ci.draw_line(p + Vector2(-w * 0.08, h * 0.06), p + Vector2(-w * 0.12, h * 0.18), Color("dbc28b"), 3.0, true)
	ci.draw_line(p + Vector2(-w * 0.20, h * 0.22), p + Vector2(w * 0.20, h * 0.22), Color("c6a976"), 2.5, true)
	ci.draw_circle(p + Vector2(0, h * 0.275), w * 0.045, Color("c2a175"), true, -1.0, true)


static func draw_crests(ci: CanvasItem, bounds: Rect2, t: float) -> void:
	for i: int in 16:
		var pt := bounds.position + bounds.size * Vector2(fposmod(i*0.618+0.08,1.0),fposmod(i*0.431+t*0.012,1.0))
		var width := 10.0 + 8.0 * (i%4)
		ci.draw_polyline(PackedVector2Array([pt+Vector2(-width,0),pt+Vector2(-3,2),pt+Vector2(6,1),pt+Vector2(width,-1)]),Color(0.5,0.75,0.78,0.22),1.4,true)
