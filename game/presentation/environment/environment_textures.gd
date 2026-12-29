class_name EnvironmentTextures
extends RefCounted
## Shared baked gradient textures (created once, reused by every ArenaEnvironment, so rebuilding
## the layout never allocates textures). GradientTexture2D radial fills are supported by the
## gl_compatibility renderer. All colours derive from VoidTokens.

const SIZE: int = 128

static var _glow: GradientTexture2D
static var _vignette: GradientTexture2D
static var _edge: GradientTexture2D
static var _exterior_stone: ImageTexture
static var _exterior_feather: Shader


## White soft round light; tint with Sprite2D.modulate and draw with additive blend.
static func glow() -> GradientTexture2D:
	if _glow == null:
		_glow = _radial([0.0, 0.3, 0.65, 1.0], [1.0, 0.55, 0.15, 0.0], Color.WHITE)
	return _glow


## Transparent until 88 percent of the radius, then darkens (stretch over the dressed area).
static func vignette() -> GradientTexture2D:
	if _vignette == null:
		_vignette = _radial([0.0, 0.88, 1.0], [0.0, 0.0, 0.82], VoidTokens.OUTLINE)
	return _vignette


## White ring that is empty in the middle; tinted red by the boss-enraged ambient shift.
static func edge_glow() -> GradientTexture2D:
	if _edge == null:
		_edge = _radial([0.0, 0.7, 1.0], [0.0, 0.0, 1.0], Color.WHITE)
	return _edge


static func _radial(offsets: Array, alphas: Array, tint: Color) -> GradientTexture2D:
	var g := Gradient.new()
	var offs := PackedFloat32Array()
	var cols := PackedColorArray()
	for i: int in range(offsets.size()):
		offs.append(float(offsets[i]))
		cols.append(Color(tint.r, tint.g, tint.b, float(alphas[i])))
	g.offsets = offs
	g.colors = cols
	var t := GradientTexture2D.new()
	t.gradient = g
	t.width = SIZE
	t.height = SIZE
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.5)
	t.fill_to = Vector2(1.0, 0.5)
	return t


## Small seamless masonry pattern for the dark area OUTSIDE the authored floor.
## Uses the same 90–200 × 56–100 world-unit flagstone dimensions, mortar,
## alternating rows and bevel language as EnvironmentLayout. One shared 512×320
## texture (no new asset, global RNG, viewport-sized image or new gameplay marks).
## The shared exterior shader matches the neutral vignette at the floor boundary.
static func exterior_stone() -> ImageTexture:
	if _exterior_stone != null:
		return _exterior_stone
	var image := Image.create(512, 320, false, Image.FORMAT_RGB8)
	image.fill(Color(0.38, 0.38, 0.38))
	var widths := [[112, 176, 128, 96], [160, 192, 160], [144, 96, 160, 112], [192, 128, 192]]
	var offset := [0, -64, -36, -100]
	for row: int in 4:
		var x: int = offset[row]
		for i: int in widths[row].size():
			var w: int = widths[row][i]
			var gray: float = 0.73 + float((row * 7 + i * 3) % 5) * 0.027
			# Draw adjacent copies clipped to the small texture so its outer
			# boundary is just another stone seam, including shifted rows.
			for copy: int in [-1, 0, 1]:
				var p := Vector2i(x + copy * 512, row * 80)
				var face := Rect2i(p + Vector2i(2, 2), Vector2i(w - 4, 76))
				_fill_tile_rect(image, face, Color(gray, gray, gray))
				_fill_tile_rect(image, Rect2i(face.position, Vector2i(face.size.x, 2)), Color(gray + 0.07, gray + 0.07, gray + 0.07))
				_fill_tile_rect(image, Rect2i(face.position + Vector2i(0, 73), Vector2i(face.size.x, 3)), Color(gray - 0.08, gray - 0.08, gray - 0.08))
			x += w
	_exterior_stone = ImageTexture.create_from_image(image)
	return _exterior_stone


static func _fill_tile_rect(image: Image, rect: Rect2i, color: Color) -> void:
	var clipped := rect.intersection(Rect2i(Vector2i.ZERO, image.get_size()))
	if clipped.has_area():
		image.fill_rect(clipped, color)


## Exterior only: match the old vignette's measured neutral dark edge. Texture
## contrast stays nearly zero at the seam and gradually returns at a subtle
## level outside the floor, without touching a pixel of the native floor.
static func exterior_feather_shader() -> Shader:
	if _exterior_feather == null:
		_exterior_feather = Shader.new()
		_exterior_feather.code = """
shader_type canvas_item;
render_mode unshaded;

uniform vec2 exterior_origin;
uniform vec2 floor_min;
uniform vec2 floor_max;
varying vec2 floor_local;

void vertex() {
	floor_local = VERTEX + exterior_origin;
}

void fragment() {
	vec2 outside = max(max(floor_min - floor_local, floor_local - floor_max), vec2(0.0));
	float fade = smoothstep(12.0, 160.0, length(outside));
	float tile = texture(TEXTURE, UV).r - 0.75;
	vec3 boundary = vec3(18.0, 19.0, 21.0) / 255.0;
	vec3 outer = vec3(14.0, 16.0, 19.0) / 255.0;
	vec3 stone = mix(boundary, outer, fade) + vec3(tile * mix(0.003, 0.042, fade));
	COLOR = vec4(stone, 1.0);
}
"""
	return _exterior_feather
