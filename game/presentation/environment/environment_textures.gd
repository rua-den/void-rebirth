class_name EnvironmentTextures
extends RefCounted
## Shared baked gradient textures (created once, reused by every ArenaEnvironment, so rebuilding
## the layout never allocates textures). GradientTexture2D radial fills are supported by the
## gl_compatibility renderer. All colours derive from VoidTokens.

const SIZE: int = 128

static var _glow: GradientTexture2D
static var _vignette: GradientTexture2D
static var _edge: GradientTexture2D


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
