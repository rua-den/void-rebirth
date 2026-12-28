extends Control
## Decorative scene strip, not a map or traversal surface. Hollow Reach crops the menu master.
## Other available cards use the stock layered scene; locked cards stay dark and hatched.

const HollowReachArt = preload("res://game/presentation/screens/world/hollow_reach_art.gd")
const Glow = preload("res://game/presentation/ui/shared/ui_glow.gd")
const AreaTheme = preload("res://game/presentation/environment/area_theme.gd")

var locked: bool = false
var use_hollow_reach: bool = false
var area_id: StringName = &"area_01"
## 0: no field sign; 1: the old returning trail; 2: an earned crossing.
var field_sign_phase: int = 0
var _crop: AtlasTexture
## Reserve the right stair tread, outside the measured title/story ink. Master
## bounds include both routes, heel/toe polygon extents, and their antialiasing.
const FIELD_TREAD_SHIFT: float = 345.0
const FIELD_TREAD_BOUNDS := Rect2(1249, 786, 177, 78)


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true



func _ready() -> void:
	if use_hollow_reach and not locked:
		_crop = HollowReachArt.card_crop()
		if _crop != null:
			texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR


func _draw() -> void:
	var box := Rect2(Vector2.ZERO, size)
	if AreaTheme.has_theme(area_id):
		_paint_themed(box)
		return
	if locked:
		draw_rect(box, Color("0f141c"))
		var hatch: Color = Color(1.0, 1.0, 1.0, 0.05)
		var step: float = 18.0
		var x: float = -size.y
		while x < size.x:
			draw_line(Vector2(x, size.y), Vector2(x + size.y, 0.0), hatch, 2.0)
			x += step
		draw_texture_rect(Glow.vignette(Color(0.0, 0.0, 0.0, 0.7), 0.3), box, false)
		return
	if _crop != null:
		var art_size: Vector2 = _crop.get_size()
		var art_scale := maxf(size.x / art_size.x, size.y / art_size.y)
		var fitted := art_size * art_scale
		var origin := (size - fitted) * 0.5
		draw_texture_rect(_crop, Rect2(origin, fitted), false)
		_paint_scrim()
		if field_sign_phase != 0 and _field_sign_fits(origin, art_scale):
			_paint_bootprints(origin, art_scale)
		return
	draw_texture_rect(Glow.vertical(Color("101722"), Color("1d2635")), box, false)
	var ground: float = size.y * 0.72
	draw_rect(Rect2(0.0, ground, size.x, size.y - ground), Color("151b26"))
	draw_line(Vector2(0.0, ground), Vector2(size.x, ground), Color(1.0, 1.0, 1.0, 0.07), 2.0)
	# Pillar and lantern glow on the left, crystals on the right.
	var lantern: Vector2 = Vector2(size.x * 0.16, size.y * 0.3)
	draw_texture_rect(Glow.radial(Color(VoidTokens.LANTERN_AMBER.r, VoidTokens.LANTERN_AMBER.g, VoidTokens.LANTERN_AMBER.b, 0.45), 128, 0.05), Rect2(lantern - Vector2(70, 70), Vector2(140, 140)), false)
	draw_rect(Rect2(size.x * 0.16 - 9.0, size.y * 0.18, 18.0, size.y), Color("222b39"))
	draw_rect(Rect2(lantern.x - 6.0, lantern.y - 8.0, 12.0, 18.0), VoidTokens.LANTERN_AMBER)
	for shard: Vector3 in [Vector3(0.8, 0.5, 11.0), Vector3(0.86, 0.34, 15.0), Vector3(0.92, 0.55, 9.0)]:
		var foot: Vector2 = Vector2(size.x * shard.x, ground + 6.0)
		var height: float = size.y * shard.y
		var half: float = shard.z
		var apex: Vector2 = foot + Vector2(2.0, -height)
		draw_colored_polygon(PackedVector2Array([foot + Vector2(-half, 0.0), foot + Vector2(-half * 0.9, -height * 0.7), apex, foot]), VoidTokens.CRYSTAL_DEEP)
		draw_colored_polygon(PackedVector2Array([foot, apex, foot + Vector2(half * 0.9, -height * 0.65), foot + Vector2(half, 0.0)]), VoidTokens.CRYSTAL_VIOLET)
	draw_texture_rect(Glow.vignette(Color(0.0, 0.0, 0.0, 0.55), 0.4), box, false)
	_paint_scrim()


## The area's own sky, ground and arena props; dimmed while the area is not open.
func _paint_themed(box: Rect2) -> void:
	if area_id in [AreaTheme.CANOPY, AreaTheme.THRESHOLD]:
		_paint_frontier(box, area_id == AreaTheme.CANOPY)
		return
	if area_id == AreaTheme.RUST:
		draw_rect(Rect2(Vector2.ZERO,size),Color("233038"))
		for i: int in 6:
			var x := size.x*i/5.0
			draw_line(Vector2(x,0),Vector2(x+size.x*0.18,size.y),Color("354448"),3.0)
		for i: int in 3:
			AreaTheme.RustDressing.draw_machine(self,Vector2(size.x*(0.16+i*0.31),size.y*0.82),size.x*(0.14+0.02*(i%2)),size.y*(0.59+0.12*(i%2)))
		AreaTheme.RustDressing.draw_steam(self,Rect2(Vector2.ZERO,size),0.0)
		return
	if area_id == AreaTheme.ABBEY:
		draw_texture_rect(Glow.vertical(Color("101b38"), Color("4a788b")), box, false)
		var water := size.y * 0.68
		draw_rect(Rect2(0, water, size.x, size.y - water), Color("244757"))
		for i: int in 6:
			var f := Vector2(size.x*(i+0.5)/6.0,water)
			AreaTheme.AbbeyDressing.draw_arch(self,f,size.x*0.12,size.y*(0.45+0.1*(i%2)))
			draw_line(f+Vector2(-11,10),f+Vector2(13,10),Color("53696a"),2)
		AreaTheme.AbbeyDressing.draw_crests(self,Rect2(0,water,size.x,size.y-water),0.0)
		if locked:
			draw_rect(box,Color(0.02,0.04,0.07,0.38))
		_paint_scrim()
		return
	if area_id == AreaTheme.CINDER:
		draw_texture_rect(Glow.vertical(Color("321729"), Color("f47839")), box, false)
		draw_circle(size * Vector2(0.68, 0.39), size.y * 0.24, Color("ffd991"))
		for layer: int in 3:
			var ridge := PackedVector2Array([Vector2(0, size.y)])
			for i: int in 25:
				var y := 0.42 + layer * 0.15 + sin(i * 0.8 + layer) * 0.11 + cos(i * 1.7) * 0.065
				ridge.append(size * Vector2(i / 24.0, y))
			ridge.append(size)
			draw_colored_polygon(ridge, [Color("a54430"), Color("602636"), Color("261c2b")][layer])
		AreaTheme.draw_embers(self, box, 0.0)
		_paint_scrim()
		return
	var marsh: bool = area_id == AreaTheme.MARSH
	var sky_top := Color("0b1a18") if marsh else Color("1d1a22")
	var sky_low := Color("2f5746") if marsh else Color("7a6448")
	var soil := Color("14261f") if marsh else Color("4a4337")
	var ground: float = size.y * 0.7
	draw_texture_rect(Glow.vertical(sky_top, sky_low), Rect2(0.0, 0.0, size.x, ground), false)
	draw_rect(Rect2(0.0, ground, size.x, size.y - ground), soil)
	draw_line(Vector2(0.0, ground), Vector2(size.x, ground), Color(sky_low.lightened(0.3), 0.6), 2.0)
	var light := Vector2(size.x * (0.3 if marsh else 0.72), size.y * 0.32)
	var glow := Color(0.55, 1.0, 0.55, 0.4) if marsh else Color(1.0, 0.82, 0.5, 0.42)
	draw_texture_rect(Glow.radial(glow, 128, 0.05), Rect2(light - Vector2.ONE * size.y * 0.55, Vector2.ONE * size.y * 1.1), false)
	var props: Array[EnvironmentLayout.Prop] = []
	var kinds: Array[int] = []
	if marsh:
		draw_set_transform(Vector2(size.x * 0.55, ground + size.y * 0.13), 0.0, Vector2(1.0, 0.16))
		draw_circle(Vector2.ZERO, size.x * 0.24, Color("0a1f22"))
		draw_set_transform(Vector2.ZERO)
		kinds = [EnvironmentLayout.Kind.DEAD_TREE, EnvironmentLayout.Kind.REEDS, EnvironmentLayout.Kind.REEDS,
			EnvironmentLayout.Kind.DEAD_TREE, EnvironmentLayout.Kind.REEDS]
	else:
		kinds = [EnvironmentLayout.Kind.SCAFFOLD, EnvironmentLayout.Kind.BLOCKS, EnvironmentLayout.Kind.BLOCKS,
			EnvironmentLayout.Kind.SCAFFOLD, EnvironmentLayout.Kind.BLOCKS]
	var xs: Array[float] = [0.12, 0.27, 0.68, 0.85, 0.93]
	for i: int in kinds.size():
		var prop := EnvironmentLayout.Prop.new()
		prop.kind = kinds[i]
		prop.foot = Vector2(size.x * xs[i], ground + size.y * 0.1)
		prop.height = size.y * (0.62 if i == 0 or i == 3 else 0.34)
		prop.size = size.y * (0.34 if kinds[i] == EnvironmentLayout.Kind.SCAFFOLD else 0.2)
		prop.seed_value = 101 + i * 13
		props.append(prop)
	EnvironmentPainter.draw_props(self, props, false)
	if locked:
		draw_rect(box, Color(0.02, 0.03, 0.05, 0.42))
	draw_texture_rect(Glow.vignette(Color(0.0, 0.0, 0.0, 0.6), 0.4), box, false)
	_paint_scrim()


func _paint_frontier(box: Rect2, canopy: bool) -> void:
	var sky := Color("233c3b") if canopy else Color("211933")
	var horizon := Color("747673") if canopy else Color("554271")
	draw_texture_rect(Glow.vertical(sky, horizon), box, false)
	var floor_y := size.y * 0.75
	draw_rect(Rect2(0, floor_y, size.x, size.y - floor_y), sky.darkened(0.24))
	if canopy:
		var trees: Array[EnvironmentLayout.Prop] = []
		for i in 10:
			var trunk := EnvironmentLayout.Prop.new()
			trunk.kind = EnvironmentLayout.Kind.DEAD_TREE
			trunk.foot = Vector2(size.x * ((i + 0.5) / 10.0), floor_y + 6.0)
			trunk.size = 4.0 + float(i % 3) * 2.5
			trunk.height = size.y * (0.68 + (i % 3) * 0.16)
			trunk.seed_value = 173 + 7 * i
			trunk.tint = Color("e3dfcd").darkened((i % 3) * 0.13)
			trees.append(trunk)
		EnvironmentPainter.draw_props(self, trees, true)
		AreaTheme.FrontierDressing.draw_petals(self, box, 0.0)
	else:
		var crack := PackedVector2Array()
		for i in 17:
			crack.append(Vector2(size.x * i / 16.0,
				size.y * (0.37 + sin(i * 2.1) * 0.13 + cos(i) * 0.14)))
		draw_polyline(crack, Color("20182c"), 6.0, true)
		draw_polyline(crack, Color("aca0be"), 2.0, true)
		for i in 10:
			var p := Vector2(size.x * ((i + 0.5) / 10.0), floor_y - size.y * 0.16 * (i % 4))
			AreaTheme.FrontierDressing.draw_shard(self, p, 8.0 + i % 3 * 5.0, size.y * 0.31, 0.12)
	if locked:
		draw_rect(box, Color(0.02, 0.03, 0.05, 0.42))
	_paint_scrim()


func _paint_scrim() -> void:
	# Scrim so the title stays readable over any art.
	draw_texture_rect(Glow.vertical(Color(0.04, 0.05, 0.08, 0.0), Color(0.04, 0.05, 0.08, 0.88)), Rect2(0.0, size.y * 0.35, size.x, size.y * 0.65), false)


## Keep all decorative ink off the text, including after a future title/copy or
## layout change. If a narrower/cropped card cannot fit the entire sign, retain
## the narrative label rather than clipping a route or covering its letters.
func _field_sign_fits(origin: Vector2, art_scale: float) -> bool:
	var bounds := Rect2(
		origin + (FIELD_TREAD_BOUNDS.position - _crop.region.position) * art_scale,
		FIELD_TREAD_BOUNDS.size * art_scale)
	if not Rect2(Vector2.ZERO, size).encloses(bounds):
		return false
	var world_bounds := Rect2(get_global_rect().position + bounds.position, bounds.size)
	for label_name: String in ["AreaTitle", "AreaFieldSign"]:
		var label := get_parent().get_node_or_null(label_name) as Label
		if label == null:
			continue
		var width := label.get_theme_font("font").get_string_size(
			label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, label.get_theme_font_size("font_size")).x
		var ink := label.get_global_rect()
		# These card labels are left-aligned. Leave a pad around outlines and
		# consider the whole label line vertically rather than a glyph estimate.
		ink.size.x = width
		if world_bounds.intersects(ink.grow(6.0)):
			return false
	return true


## In *master-image* coordinates, on the actual stair treads. The narrow picker
## and the expanded menu crop different regions; both must keep mud on stone.
func _paint_bootprints(origin: Vector2, art_scale: float) -> void:
	# Toe points uphill (negative y); the old prints curl and face back out.
	var old := [
		Vector3(1021, 847, -0.48), Vector3(1005, 837, -0.85),
		Vector3(980, 824, -1.28), Vector3(958, 818, -1.68),
		Vector3(935, 825, -2.27), Vector3(922, 837, -2.82),
		Vector3(916, 848, -3.02),
	]
	var old_ash := Color("948477ac")
	for step: Vector3 in old:
		_bootprint(origin, art_scale, step, old_ash)
	if field_sign_phase != 2:
		return
	for step: Vector3 in [Vector3(944, 851, 0.79), Vector3(966, 838, 0.81),
			Vector3(990, 825, 0.92), Vector3(1018, 815, 0.87),
			Vector3(1043, 806, 0.94), Vector3(1068, 798, 0.91)]:
		_bootprint(origin, art_scale, step, Color("b5a18bbd"))


## Split toe and heel, softer and shorter with depth; no line, arrows or VFX.
func _bootprint(origin: Vector2, scale_to: float, step: Vector3, ink: Color) -> void:
	var at := origin + (Vector2(step.x + FIELD_TREAD_SHIFT, step.y) - _crop.region.position) * scale_to
	var depth := clampf((step.y - 780.0) / 75.0, 0.2, 1.0)
	var width := lerpf(3.2, 5.4, depth) * scale_to
	var length := lerpf(4.7, 7.6, depth) * scale_to
	var toe := Vector2(sin(step.z), -cos(step.z) * 0.62)
	var side := Vector2(cos(step.z), sin(step.z) * 0.62)
	draw_colored_polygon(PackedVector2Array([
		at + side * width, at + side * (0.64 * width) + toe * length,
		at - side * (0.5 * width) + toe * (0.94 * length),
		at - side * width, at - toe * (length * 0.17)]), ink)
	var heel := at - toe * (length * 0.75)
	draw_line(heel - side * (width * 0.66), heel + side * (width * 0.6),
		ink.darkened(0.08), maxf(1.0, scale_to * 3.1), true)
