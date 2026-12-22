extends Control
## One opaque menu backdrop behind the live UI. The procedural layers remain the fallback
## and retain their stock combat composition. No decorative layer can take focus or input.

const HollowReachArt = preload("res://game/presentation/screens/world/hollow_reach_art.gd")
const Glow = preload("res://game/presentation/ui/shared/ui_glow.gd")

enum Mode { MENU, COMBAT }

const LAYER_NAMES: Array[String] = ["Sky", "Floor", "Pillars", "Light", "Crystals", "Vignette"]

var _mode: Mode = Mode.MENU
var _layers: Dictionary = {}
var _menu_raster: TextureRect


class Layer extends Control:
	var painter: Callable
	func _draw() -> void:
		if painter.is_valid():
			painter.call(self)


func _ready() -> void:
	name = "MenuBackdrop"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_add_layer("Sky", _paint_sky)
	_add_layer("Floor", _paint_floor)
	_add_layer("Pillars", _paint_pillars)
	_add_layer("Light", _paint_light)
	_add_layer("Crystals", _paint_crystals)
	_add_layer("Vignette", _paint_vignette)
	_menu_raster = TextureRect.new()
	_menu_raster.name = "HollowReachBackdrop"
	_menu_raster.texture = HollowReachArt.load_master()
	_menu_raster.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_menu_raster.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_menu_raster.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_menu_raster.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_menu_raster.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_menu_raster)
	set_mode(_mode)


func layer_names() -> Array[String]:
	var names: Array[String] = []
	for child: Node in get_children():
		names.append(String(child.name))
	return names


## Combat keeps only sky, soft pillars and vignette so the arena stays the brightest thing.
func set_mode(mode: Mode) -> void:
	_mode = mode
	var menu: bool = mode == Mode.MENU
	if _menu_raster == null:
		return
	var use_raster := menu and _menu_raster.texture != null
	_menu_raster.visible = use_raster
	(_layers["Sky"] as Control).visible = not use_raster
	(_layers["Floor"] as Control).visible = menu and not use_raster
	(_layers["Pillars"] as Control).visible = not use_raster
	(_layers["Light"] as Control).visible = not use_raster
	(_layers["Crystals"] as Control).visible = menu and not use_raster
	(_layers["Vignette"] as Control).visible = not use_raster
	(_layers["Pillars"] as Control).modulate.a = 1.0 if menu else 0.55
	(_layers["Light"] as Control).modulate.a = 1.0 if menu else 0.45


func _add_layer(layer_name: String, painter: Callable) -> void:
	var layer := Layer.new()
	layer.name = "Layer_" + layer_name
	layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.painter = painter
	add_child(layer)
	_layers[layer_name] = layer


func _paint_sky(layer: Control) -> void:
	var size: Vector2 = layer.size
	layer.draw_texture_rect(Glow.vertical(VoidTokens.STONE_DEEP, Color("141b27")), Rect2(Vector2.ZERO, Vector2(size.x, size.y * 0.62)), false)
	layer.draw_texture_rect(Glow.vertical(Color("141b27"), Color("0d121a")), Rect2(Vector2(0.0, size.y * 0.62), Vector2(size.x, size.y * 0.38)), false)
	# Far wall: faint arch ribs so the horizon reads as a hall, not a flat gradient.
	var rib: Color = Color(1.0, 1.0, 1.0, 0.025)
	for index: int in range(9):
		var x: float = size.x * (0.08 + 0.105 * index)
		layer.draw_line(Vector2(x, size.y * 0.1), Vector2(x, size.y * 0.62), rib, 2.0)


func _paint_floor(layer: Control) -> void:
	var size: Vector2 = layer.size
	var horizon: float = size.y * 0.62
	var vanishing: Vector2 = Vector2(size.x * 0.5, horizon - size.y * 0.04)
	var tile: Color = Color(VoidTokens.STONE_FLOOR_LIGHT.r, VoidTokens.STONE_FLOOR_LIGHT.g, VoidTokens.STONE_FLOOR_LIGHT.b, 0.28)
	for index: int in range(-10, 11):
		var foot: Vector2 = Vector2(size.x * 0.5 + index * size.x * 0.12, size.y)
		layer.draw_line(vanishing, foot, tile, 1.5)
	var rows: int = 7
	for row: int in range(1, rows + 1):
		var t: float = pow(float(row) / rows, 2.0)
		var y: float = horizon + (size.y - horizon) * t
		layer.draw_line(Vector2(0.0, y), Vector2(size.x, y), tile, 1.5)
	# Gold ring motif echoing the arena floor, flattened by perspective.
	var centre: Vector2 = Vector2(size.x * 0.5, size.y * 0.8)
	_ellipse(layer, centre, Vector2(size.x * 0.17, size.y * 0.085), Color(VoidTokens.GOLD.r, VoidTokens.GOLD.g, VoidTokens.GOLD.b, 0.22), 3.0)
	_ellipse(layer, centre, Vector2(size.x * 0.115, size.y * 0.056), Color(VoidTokens.GOLD.r, VoidTokens.GOLD.g, VoidTokens.GOLD.b, 0.12), 2.0)


func _paint_pillars(layer: Control) -> void:
	var size: Vector2 = layer.size
	for side: int in [-1, 1]:
		var cx: float = size.x * (0.038 if side < 0 else 0.962)
		var width: float = size.x * 0.045
		var top: float = size.y * 0.2
		var body := Rect2(cx - width * 0.5, top, width, size.y * 0.8)
		layer.draw_rect(body, Color("252f3e"))
		layer.draw_rect(Rect2(body.position, Vector2(width * 0.28, body.size.y)), Color(1.0, 1.0, 1.0, 0.04))
		layer.draw_rect(Rect2(Vector2(body.end.x - width * 0.22, body.position.y), Vector2(width * 0.22, body.size.y)), Color(0.0, 0.0, 0.0, 0.28))
		# Courses of stone.
		for course: int in range(1, 9):
			var y: float = top + course * size.y * 0.095
			layer.draw_line(Vector2(body.position.x, y), Vector2(body.end.x, y), Color(0.0, 0.0, 0.0, 0.35), 2.0)
		layer.draw_rect(Rect2(cx - width * 0.62, top - 14.0, width * 1.24, 18.0), Color("222b39"))
		layer.draw_rect(Rect2(cx - width * 0.62, top - 14.0, width * 1.24, 3.0), Color(1.0, 1.0, 1.0, 0.07))
		# Lantern housing hung from the cap.
		var lamp := Rect2(cx - 14.0, top + 26.0, 28.0, 40.0)
		layer.draw_line(Vector2(cx, top + 4.0), Vector2(cx, lamp.position.y), Color("0b1017"), 3.0)
		layer.draw_rect(lamp, Color("0b1017"))
		layer.draw_rect(lamp.grow(-5.0), VoidTokens.LANTERN_AMBER)
		layer.draw_rect(Rect2(lamp.position.x + 5.0, lamp.position.y + 5.0, lamp.size.x - 10.0, 8.0), Color("ffd08a"))


func _paint_light(layer: Control) -> void:
	var size: Vector2 = layer.size
	for side: int in [-1, 1]:
		var centre: Vector2 = Vector2(size.x * (0.038 if side < 0 else 0.962), size.y * 0.2 + 46.0)
		var radius: float = size.y * 0.52
		layer.draw_texture_rect(Glow.radial(Color(VoidTokens.LANTERN_AMBER.r, VoidTokens.LANTERN_AMBER.g, VoidTokens.LANTERN_AMBER.b, 0.5), 256, 0.05), Rect2(centre - Vector2(radius, radius), Vector2(radius, radius) * 2.0), false)
	var title_glow: Vector2 = Vector2(size.x * 0.34, size.y * 0.2)
	layer.draw_texture_rect(Glow.radial(Color(VoidTokens.LANTERN_AMBER.r, VoidTokens.LANTERN_AMBER.g, VoidTokens.LANTERN_AMBER.b, 0.16), 256, 0.0), Rect2(Vector2(size.x * 0.5, size.y * 0.2) - title_glow, title_glow * 2.0), false)
	var floor_centre: Vector2 = Vector2(size.x * 0.5, size.y * 0.8)
	var spread: Vector2 = Vector2(size.x * 0.3, size.y * 0.16)
	layer.draw_texture_rect(Glow.radial(Color(VoidTokens.GOLD.r, VoidTokens.GOLD.g, VoidTokens.GOLD.b, 0.12), 256, 0.0), Rect2(floor_centre - spread, spread * 2.0), false)


func _paint_crystals(layer: Control) -> void:
	var size: Vector2 = layer.size
	var clusters: Array[Dictionary] = [
		{"base": Vector2(size.x * 0.17, size.y * 0.97), "scale": 1.0},
		{"base": Vector2(size.x * 0.83, size.y * 0.98), "scale": 0.85},
	]
	for cluster: Dictionary in clusters:
		var base: Vector2 = cluster["base"]
		var scale: float = float(cluster["scale"]) * size.y / 1080.0
		var glow: float = 230.0 * scale
		layer.draw_texture_rect(Glow.radial(Color(VoidTokens.CRYSTAL_VIOLET.r, VoidTokens.CRYSTAL_VIOLET.g, VoidTokens.CRYSTAL_VIOLET.b, 0.30), 256, 0.0), Rect2(base - Vector2(glow, glow * 1.5), Vector2(glow, glow) * 2.0), false)
		# Shards: x offset, height, half width.
		var shards: Array[Vector3] = [Vector3(-70.0, 150.0, 28.0), Vector3(-20.0, 250.0, 36.0), Vector3(36.0, 190.0, 30.0), Vector3(82.0, 110.0, 22.0)]
		for shard: Vector3 in shards:
			var foot: Vector2 = base + Vector2(shard.x, 0.0) * scale
			var height: float = shard.y * scale
			var half: float = shard.z * scale
			var apex: Vector2 = foot + Vector2(half * 0.2, -height)
			var shoulder_l: Vector2 = foot + Vector2(-half, -height * 0.7)
			var shoulder_r: Vector2 = foot + Vector2(half, -height * 0.65)
			layer.draw_colored_polygon(PackedVector2Array([foot + Vector2(-half * 0.8, 0.0), shoulder_l, apex, foot + Vector2(half * 0.05, 0.0)]), VoidTokens.CRYSTAL_DEEP)
			layer.draw_colored_polygon(PackedVector2Array([foot + Vector2(half * 0.05, 0.0), apex, shoulder_r, foot + Vector2(half * 0.8, 0.0)]), VoidTokens.CRYSTAL_VIOLET)
			layer.draw_line(apex, foot + Vector2(half * 0.05, 0.0), Color(1.0, 1.0, 1.0, 0.25), 2.0)
			layer.draw_polyline(PackedVector2Array([foot + Vector2(-half * 0.8, 0.0), shoulder_l, apex, shoulder_r, foot + Vector2(half * 0.8, 0.0)]), VoidTokens.OUTLINE, 2.0)


func _paint_vignette(layer: Control) -> void:
	layer.draw_texture_rect(Glow.vignette(Color(0.015, 0.02, 0.03, 0.78), 0.55), Rect2(Vector2.ZERO, layer.size), false)


func _ellipse(layer: Control, centre: Vector2, radii: Vector2, color: Color, width: float) -> void:
	var points := PackedVector2Array()
	for step: int in range(65):
		var angle: float = TAU * float(step) / 64.0
		points.append(centre + Vector2(cos(angle) * radii.x, sin(angle) * radii.y))
	layer.draw_polyline(points, color, width, true)
