class_name EnemyShapeBatch
extends RefCounted
## Batched drawing primitives for the code-drawn enemies. Presentation only.
##
## Godot's Compatibility canvas renderer spends one GPU draw call on every draw_colored_polygon,
## draw_circle, draw_polyline and draw_arc command (an antialiased circle costs two and an
## antialiased polyline three), while consecutive draw_primitive commands that share one texture
## are merged into a single call even across different nodes. A 30-part enemy therefore cost ~190
## draw calls and a wave of ten cost ~2000. Every shape here is emitted as textured primitives
## against ONE shared texture, so a whole wave collapses into a handful of calls.
##
## The texture is a single mip-mapped antialiased disc. Flat colour samples its opaque centre,
## discs and ellipses sample the whole disc, and strokes/feathers get their antialiasing from
## vertex alpha. Callers must draw on a CanvasItem whose texture_filter is
## TEXTURE_FILTER_LINEAR_WITH_MIPMAPS (EnemyView and EnemyPart set it) so small discs stay smooth.
##
## `canvas` is duck-typed (it only needs draw_primitive) so tests can pass a recorder.

const DISC_SIZE: int = 256
## Radius of the opaque disc inside the texture, in texels.
const DISC_RADIUS: float = 100.0
## How far the UV window extends from the texture centre; the margin holds the antialiased edge.
const DISC_EXTENT: float = 112.0
## Width of the vertex-alpha ramp that antialiases strokes, in pixels per side.
const FEATHER: float = 1.0
## Grows every disc slightly so its antialiased edge matches draw_circle(antialiased).
const DISC_BIAS: float = 0.4
## Godot's antialiased lines include their fringe in the stated width, so the opaque core is
## thinner than the stroke by this fraction of the feather (tuned against draw_polyline pixels).
const CORE_SHRINK: float = 0.8
## Longest miter, as a multiple of the half stroke width, before a join is clamped.
const MITER_LIMIT: float = 2.2

const _CENTRE_UV := Vector2(0.5, 0.5)
static var _texture: ImageTexture
static var _solid_uv := PackedVector2Array([_CENTRE_UV, _CENTRE_UV, _CENTRE_UV, _CENTRE_UV])
static var _disc_uv := PackedVector2Array([
	Vector2(0.5 - DISC_EXTENT / DISC_SIZE, 0.5 - DISC_EXTENT / DISC_SIZE),
	Vector2(0.5 + DISC_EXTENT / DISC_SIZE, 0.5 - DISC_EXTENT / DISC_SIZE),
	Vector2(0.5 + DISC_EXTENT / DISC_SIZE, 0.5 + DISC_EXTENT / DISC_SIZE),
	Vector2(0.5 - DISC_EXTENT / DISC_SIZE, 0.5 + DISC_EXTENT / DISC_SIZE)])


## The shared texture, built once on first use (EnemyLayer asks for it at start-up).
static func texture() -> Texture2D:
	if _texture == null:
		_texture = ImageTexture.create_from_image(_build_disc_image())
	return _texture


static func _build_disc_image() -> Image:
	var img: Image = Image.create(DISC_SIZE, DISC_SIZE, false, Image.FORMAT_RGBA8)
	img.fill(Color(1.0, 1.0, 1.0, 0.0))
	var centre: float = float(DISC_SIZE) * 0.5
	for y: int in DISC_SIZE:
		var dy: float = float(y) + 0.5 - centre
		if absf(dy) > DISC_RADIUS + 1.0:
			continue
		var half: float = sqrt(maxf(0.0, DISC_RADIUS * DISC_RADIUS - dy * dy))
		var span_from: int = maxi(0, int(floor(centre - half)) - 2)
		var span_to: int = mini(DISC_SIZE - 1, int(ceil(centre + half)) + 2)
		for x: int in range(span_from, span_to + 1):
			var dx: float = float(x) + 0.5 - centre
			var alpha: float = clampf(DISC_RADIUS + 0.5 - sqrt(dx * dx + dy * dy), 0.0, 1.0)
			if alpha > 0.0:
				img.set_pixel(x, y, Color(1.0, 1.0, 1.0, alpha))
	img.generate_mipmaps()
	return img


static func with_alpha(color: Color, alpha: float) -> Color:
	return Color(color.r, color.g, color.b, alpha)


## Flat quad. `a`..`d` go round the outline (two triangles: a-b-c and a-c-d).
static func quad(canvas: Object, a: Vector2, b: Vector2, c: Vector2, d: Vector2, color: Color) -> void:
	canvas.draw_primitive(PackedVector2Array([a, b, c, d]), PackedColorArray([color, color, color, color]), _solid_uv, texture())


## Quad with one colour per corner, used for the antialiasing feather.
static func quad_shaded(canvas: Object, a: Vector2, b: Vector2, c: Vector2, d: Vector2,
		ca: Color, cb: Color, cc: Color, cd: Color) -> void:
	canvas.draw_primitive(PackedVector2Array([a, b, c, d]), PackedColorArray([ca, cb, cc, cd]), _solid_uv, texture())


## Triangle drawn as a quad with a repeated corner: the batcher starts a new GPU call whenever the
## primitive point count changes, so every command here has four points.
static func triangle(canvas: Object, a: Vector2, b: Vector2, c: Vector2, color: Color) -> void:
	quad(canvas, a, b, c, c, color)


## Antialiased filled circle: one command.
static func disc(canvas: Object, centre: Vector2, radius: float, color: Color) -> void:
	ellipse(canvas, centre, radius, radius, color)


## Antialiased filled ellipse with horizontal radius `rx` and vertical radius `ry`: one command.
static func ellipse(canvas: Object, centre: Vector2, rx: float, ry: float, color: Color) -> void:
	if rx <= 0.0 or ry <= 0.0:
		return
	var hx: float = (rx + DISC_BIAS) * DISC_EXTENT / DISC_RADIUS
	var hy: float = (ry + DISC_BIAS) * DISC_EXTENT / DISC_RADIUS
	canvas.draw_primitive(
		PackedVector2Array([centre + Vector2(-hx, -hy), centre + Vector2(hx, -hy), centre + Vector2(hx, hy), centre + Vector2(-hx, hy)]),
		PackedColorArray([color, color, color, color]), _disc_uv, texture())


## Triangulation of a simple polygon (indices into `points`). Empty when it is degenerate.
static func triangulate(points: PackedVector2Array) -> PackedInt32Array:
	if points.size() < 3:
		return PackedInt32Array()
	return Geometry2D.triangulate_polygon(points)


## Flat (not antialiased) polygon fill from a cached triangulation.
static func fill(canvas: Object, points: PackedVector2Array, triangles: PackedInt32Array, color: Color) -> void:
	for i: int in range(0, triangles.size() - 2, 3):
		triangle(canvas, points[triangles[i]], points[triangles[i + 1]], points[triangles[i + 2]], color)


## Flat (not antialiased) fill of a convex ring around `centre`: one quad per two ring points.
static func fan(canvas: Object, centre: Vector2, ring: PackedVector2Array, color: Color) -> void:
	var n: int = ring.size()
	if n < 3:
		return
	var i: int = 0
	while i + 2 <= n:
		quad(canvas, centre, ring[i], ring[(i + 1) % n], ring[(i + 2) % n], color)
		i += 2
	if n % 2 == 1:
		triangle(canvas, centre, ring[n - 1], ring[0], color)


## Antialiased stroke along `points` (centred on the path, mitered joins, butt ends). A closed
## stroke joins the last point to the first. Three commands per segment: the opaque core and a
## feather ramp on each side; with `feather` <= 0 only the core quad is drawn (crowd level of detail).
static func stroke(canvas: Object, points: PackedVector2Array, closed: bool, width: float, color: Color,
		feather: float = FEATHER) -> void:
	var rows: Array = stroke_rows(points, closed, maxf(width - feather * CORE_SHRINK, 0.0), feather)
	if rows.is_empty():
		return
	var clear: Color = with_alpha(color, 0.0)
	var count: int = rows.size()
	var last: int = count if closed else count - 1
	for i: int in last:
		var row_a: Dictionary = rows[i]
		var row_b: Dictionary = rows[(i + 1) % count]
		quad(canvas, row_a.left, row_b.left, row_b.right, row_a.right, color)
		if feather <= 0.0:
			continue
		quad_shaded(canvas, row_a.left_out, row_b.left_out, row_b.left, row_a.left, clear, clear, color, color)
		quad_shaded(canvas, row_a.right, row_b.right, row_b.right_out, row_a.right_out, color, color, clear, clear)


## Offset points of a stroke, one row per input point: the core edges and the outer feather edges.
## Pure geometry, exposed for tests.
static func stroke_rows(points: PackedVector2Array, closed: bool, width: float, feather: float = FEATHER) -> Array:
	var rows: Array = []
	var cleaned: PackedVector2Array = PackedVector2Array()
	for p: Vector2 in points:
		if cleaned.is_empty() or not cleaned[cleaned.size() - 1].is_equal_approx(p):
			cleaned.append(p)
	if closed and cleaned.size() > 1 and cleaned[0].is_equal_approx(cleaned[cleaned.size() - 1]):
		cleaned.remove_at(cleaned.size() - 1)
	var n: int = cleaned.size()
	if n < 2 or width < 0.0:
		return rows
	var half: float = width * 0.5
	for i: int in n:
		var has_prev: bool = closed or i > 0
		var has_next: bool = closed or i < n - 1
		var dir_prev: Vector2 = (cleaned[i] - cleaned[(i - 1 + n) % n]).normalized() if has_prev else Vector2.ZERO
		var dir_next: Vector2 = (cleaned[(i + 1) % n] - cleaned[i]).normalized() if has_next else Vector2.ZERO
		var normal_prev: Vector2 = Vector2(-dir_prev.y, dir_prev.x)
		var normal_next: Vector2 = Vector2(-dir_next.y, dir_next.x)
		var normal: Vector2
		if not has_prev:
			normal = normal_next
		elif not has_next:
			normal = normal_prev
		else:
			var sum: Vector2 = normal_prev + normal_next
			if sum.length_squared() < 0.0001:
				normal = normal_next
			else:
				var unit: Vector2 = sum.normalized()
				normal = unit / maxf(unit.dot(normal_next), 1.0 / MITER_LIMIT)
		rows.append({
			"left": cleaned[i] + normal * half, "right": cleaned[i] - normal * half,
			"left_out": cleaned[i] + normal * (half + feather), "right_out": cleaned[i] - normal * (half + feather),
		})
	return rows
