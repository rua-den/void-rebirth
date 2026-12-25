extends RefCounted
## Iron lanes over an old gear train. Static cutouts, slats and rivets are scenery;
## amber warning geometry never comes from this drawing code.

const IRON := Color("263039")
const GUNMETAL := Color("384247")
const RUST := Color("76503f")
const OXIDE := Color("a1714e")
const SHADOW := Color("151e23")
const EDGE := Color("82918d")


static func apply(layout: EnvironmentLayout, rng: RandomNumberGenerator) -> void:
	var b := layout.bounds
	var c := b.get_center()
	layout.mortar_color = Color("151e22")
	layout.ring_color = Color("877667")
	layout.cracks_main.clear()
	layout.cracks_fine.clear()
	layout.cracks_hi.clear()
	layout.chips.clear()
	for stone: EnvironmentLayout.Stone in layout.stones:
		for i: int in stone.cols.size():
			stone.cols[i] = stone.cols[i].lerp(IRON, 0.81)
		stone.bevel = not layout.low
	# Two offset service trenches with overhead toothed shadow. Their broken
	# edges and low contrast distinguish the floor from any closed hazard.
	for side: float in [-1.0, 1.0]:
		var x := c.x + side * b.size.x * 0.30
		var y := c.y + side * b.size.y * 0.22
		var corner := Vector2(x, y)
		_strip(layout, Rect2(x-22, layout.ground.position.y, 44, y-layout.ground.position.y), SHADOW)
		var far := layout.ground.end.x if side > 0.0 else layout.ground.position.x
		_strip(layout, Rect2(minf(x,far)-22,y-22,absf(far-x)+44,44),SHADOW)
		for i: int in range(0, int(y-layout.ground.position.y), 18 if not layout.low else 27):
			var at := Vector2(x, layout.ground.position.y+i)
			_strip(layout, Rect2(at-Vector2(21,0),Vector2(42,4)),GUNMETAL)
			_strip(layout, Rect2(at-Vector2(21,1),Vector2(42,1.5)),Color("614b3e"))
		for i: int in range(0, int(absf(far-x)), 20 if not layout.low else 30):
			_strip(layout, Rect2(x+side*i-2,y-21,4,42),GUNMETAL)
		var hub := corner + Vector2(-side*76,side*53)
		_decal(layout, _teeth(hub,65,12,0.08,0.65), Color("1c242a"))
		_decal(layout, _teeth(hub+Vector2(48,33),30,9,0.23,0.65), Color("1c242a"))
		_decal(layout, _disk(hub,31,0.65), Color("303235"))
		_decal(layout, _disk(hub,13,0.65), Color("1d272c"))
		var front := b.end.y+18
		for i: int in 2:
			var foot := Vector2(c.x+side*b.size.x*(0.18+i*0.28),b.position.y-7-6*(i%2))
			layout._add_prop(EnvironmentLayout.Kind.FORGE_DRUM, foot, 75+12*i, 86+16*i)
		layout._add_prop(EnvironmentLayout.Kind.FORGE_DRUM,Vector2(c.x+side*(b.size.x*0.5+67),c.y+side*70),99,133)
		layout._add_prop(EnvironmentLayout.Kind.FORGE_DRUM,Vector2(c.x+side*(b.size.x*0.5+109),front),80,95)
	# Fastener rows and small rust blooms on plates, never bright arrows/triangles.
	for i: int in (10 if layout.low else 28):
		var pos := c + Vector2(rng.randf_range(-0.49,0.49)*b.size.x,rng.randf_range(-0.49,0.49)*b.size.y)
		_decal(layout,_disk(pos,rng.randf_range(2.4,5.2),0.66),Color("4b3932"))
		if i%2 == 0:
			_strip(layout,Rect2(pos-Vector2(1,1),Vector2(2,2)),Color("79807a"))


static func _strip(layout: EnvironmentLayout, r: Rect2, tint: Color) -> void:
	_decal(layout, PackedVector2Array([r.position,Vector2(r.end.x,r.position.y),r.end,Vector2(r.position.x,r.end.y)]),tint)


static func _decal(layout: EnvironmentLayout, p: PackedVector2Array, tint: Color) -> void:
	var d := EnvironmentLayout.FloorDecal.new()
	d.polys.append(p)
	d.colors.append(tint)
	layout.decals.append(d)


static func _disk(c: Vector2, r: float, aspect: float) -> PackedVector2Array:
	var p := PackedVector2Array()
	for i: int in 20:
		var a := TAU*i/20.0
		p.append(c+Vector2(cos(a)*r,sin(a)*r*aspect))
	return p


static func _teeth(c: Vector2,r: float,n: int,phase: float,aspect: float=1.0) -> PackedVector2Array:
	var p := PackedVector2Array()
	for i: int in n:
		for j: int in 4:
			var a: float = TAU*(i+float([0.0,0.11,0.52,0.63][j]))/n+phase
			var length := r*(1.0 if j in [1,2] else 0.79)
			p.append(c+Vector2(cos(a)*length,sin(a)*length*aspect))
	return p


## A riveted gearbox with a cast-iron flywheel, elbow pipe, gauge, and feet.
static func draw_machine(ci: CanvasItem,f: Vector2,w: float,h: float) -> void:
	var r := Rect2(f-Vector2(w*0.48,h*0.78),Vector2(w*0.96,h*0.78))
	ci.draw_rect(r,SHADOW)
	ci.draw_rect(r.grow(-3),RUST)
	ci.draw_rect(Rect2(r.position+Vector2(3,3),Vector2(r.size.x-6,h*0.12)),GUNMETAL)
	var at := f-Vector2(w*0.08,h*0.37)
	ci.draw_colored_polygon(_teeth(at,w*0.34,11,0.08),Color("253238"))
	ci.draw_arc(at,w*0.24,0.0,TAU,32,OXIDE,2.4,true)
	for i: int in 3:
		var a := TAU*i/3.0+0.44
		ci.draw_line(at,at+Vector2(cos(a),sin(a))*w*0.23,OXIDE,w*0.056,true)
	ci.draw_circle(at,w*0.072,Color("a6a08a"))
	var pipe := PackedVector2Array([f+Vector2(-w*0.39,-h*0.57),f+Vector2(-w*0.39,-h*0.89),
		f+Vector2(-w*0.32,-h*0.96),f+Vector2(w*0.24,-h*0.96),f+Vector2(w*0.32,-h*0.88),f+Vector2(w*0.32,-h*0.63)])
	ci.draw_polyline(pipe,SHADOW,w*0.12,true)
	ci.draw_polyline(pipe,Color("71817f"),w*0.065,true)
	ci.draw_circle(f+Vector2(w*0.32,-h*0.62),w*0.095,EDGE)
	ci.draw_line(f+Vector2(w*0.32,-h*0.62),f+Vector2(w*0.36,-h*0.65),SHADOW,2.0,true)
	for side: float in [-1.0,1.0]:
		ci.draw_rect(Rect2(f+Vector2(side*w*0.34-w*0.10,-h*0.08),Vector2(w*0.20,h*0.08)),GUNMETAL)
		ci.draw_circle(f+Vector2(side*w*0.39,-h*0.71),2.1,EDGE)


## Pale wisps emerge from peripheral service pipes. Thin open lines, not the
## closed, saturated volume of a live vent attack. Full quality only.
static func draw_steam(ci: CanvasItem,b: Rect2,t: float) -> void:
	for i: int in 8:
		var f := b.position+b.size*Vector2(0.08+0.12*i,0.055 if i%2==0 else 0.95)
		var phase := fmod(t*0.22+i*0.273,1.0)
		var h := 12.0+phase*23.0
		var p := PackedVector2Array()
		for j: int in 6:
			var k := j/5.0
			p.append(f+Vector2(sin(i*1.4+k*5+phase*TAU)*6*k,-h*k-5*phase))
		ci.draw_polyline(p,Color(0.67,0.73,0.69,0.20*(1.0-phase)),2.3,true)
