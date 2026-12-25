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
			stone.cols[i] = stone.cols[i].lerp(Color("234251"), 0.82)
		stone.bevel = false
	# Three long flagstone aisles divided by channels; staggered inlay echoes a church nave.
	for side: float in [-1.0, 1.0]:
		var cx := center.x + side * play.size.x * 0.29
		var channel := Rect2(cx - 45, g.position.y, 90, g.size.y)
		_rect(layout, channel, Color("102c3a"))
		_rect(layout, Rect2(channel.position - Vector2(3, 0), Vector2(3, g.size.y)), Color("52727c"))
		_rect(layout, Rect2(Vector2(channel.end.x, g.position.y), Vector2(3, g.size.y)), Color("314c58"))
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


## A freestanding pointed arcade, suspended bronze bell and clapper.
static func draw_arch(ci: CanvasItem, f: Vector2, w: float, h: float) -> void:
	var top := f - Vector2(0,h)
	var outer := Color("38505d")
	var light := Color("738b8c")
	for side: float in [-1.0,1.0]:
		var x := w * side * 0.46
		var a := f + Vector2(x,1)
		var b := top + Vector2(x,h*0.28)
		ci.draw_line(a,b,outer,w*0.15,true)
		ci.draw_line(b,top,outer,w*0.15,true)
		ci.draw_line(a+Vector2(-3,0),b+Vector2(-3,0),light,2,true)
		ci.draw_line(b,top,light,2,true)
		ci.draw_rect(Rect2(a-Vector2(w*0.13,4),Vector2(w*0.26,5)),Color("718086"))
	ci.draw_line(top,top+Vector2(0,h*0.30),Color("81765f"),2,true)
	var p := top + Vector2(0,h*0.29)
	ci.draw_colored_polygon(PackedVector2Array([p+Vector2(-w*0.08,0),p+Vector2(w*0.08,0),p+Vector2(w*0.13,h*0.16),p+Vector2(w*0.22,h*0.21),p+Vector2(-w*0.22,h*0.21),p+Vector2(-w*0.13,h*0.16)]),Color("a29470"))
	ci.draw_line(p+Vector2(-w*0.2,h*0.21),p+Vector2(w*0.2,h*0.21),Color("d1bc86"),2,true)
	ci.draw_circle(p+Vector2(0,h*0.23),w*0.055,Color("968360"))


static func draw_crests(ci: CanvasItem, bounds: Rect2, t: float) -> void:
	for i: int in 16:
		var pt := bounds.position + bounds.size * Vector2(fposmod(i*0.618+0.08,1.0),fposmod(i*0.431+t*0.012,1.0))
		var width := 10.0 + 8.0 * (i%4)
		ci.draw_polyline(PackedVector2Array([pt+Vector2(-width,0),pt+Vector2(-3,2),pt+Vector2(6,1),pt+Vector2(width,-1)]),Color(0.5,0.75,0.78,0.22),1.4,true)
