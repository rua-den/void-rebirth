extends RefCounted
## Soft gradient textures built from code (no image files). Used for lantern glow, vignette and
## hero-stage light. Textures are cached by their parameters.

static var _cache: Dictionary = {}


## Light that fades from `color` at the centre to fully transparent at the edge.
static func radial(color: Color, extent: int = 256, hardness: float = 0.0) -> GradientTexture2D:
	var key := "r:%s:%d:%.2f" % [color.to_html(true), extent, hardness]
	if _cache.has(key):
		return _cache[key]
	var gradient := Gradient.new()
	gradient.offsets = PackedFloat32Array([0.0, clampf(hardness, 0.0, 0.9), 1.0])
	gradient.colors = PackedColorArray([color, color, Color(color.r, color.g, color.b, 0.0)])
	var texture := _texture(gradient, extent)
	_cache[key] = texture
	return texture


## Dark edge, clear centre.
static func vignette(edge: Color, clear_until: float = 0.45, extent: int = 256) -> GradientTexture2D:
	var key := "v:%s:%.2f:%d" % [edge.to_html(true), clear_until, extent]
	if _cache.has(key):
		return _cache[key]
	var gradient := Gradient.new()
	gradient.offsets = PackedFloat32Array([0.0, clampf(clear_until, 0.0, 0.95), 1.0])
	gradient.colors = PackedColorArray([Color(edge.r, edge.g, edge.b, 0.0), Color(edge.r, edge.g, edge.b, 0.0), edge])
	var texture := _texture(gradient, extent)
	_cache[key] = texture
	return texture


static func vertical(top: Color, bottom: Color, extent: int = 128) -> GradientTexture2D:
	var key := "g:%s:%s:%d" % [top.to_html(true), bottom.to_html(true), extent]
	if _cache.has(key):
		return _cache[key]
	var gradient := Gradient.new()
	gradient.colors = PackedColorArray([top, bottom])
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.width = 4
	texture.height = extent
	texture.fill_from = Vector2(0.0, 0.0)
	texture.fill_to = Vector2(0.0, 1.0)
	_cache[key] = texture
	return texture


static func horizontal(left: Color, right: Color, extent: int = 128) -> GradientTexture2D:
	var key := "h:%s:%s:%d" % [left.to_html(true), right.to_html(true), extent]
	if _cache.has(key):
		return _cache[key]
	var gradient := Gradient.new()
	gradient.colors = PackedColorArray([left, right])
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.width = extent
	texture.height = 4
	texture.fill_from = Vector2(0.0, 0.0)
	texture.fill_to = Vector2(1.0, 0.0)
	_cache[key] = texture
	return texture


static func _texture(gradient: Gradient, extent: int) -> GradientTexture2D:
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.width = extent
	texture.height = extent
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(1.0, 0.5)
	return texture
