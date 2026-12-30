@tool
class_name EnemyPart
extends Node2D
## One node of an enemy scene: a joint, optionally with drawn art. Pure joints use Shape.NONE.
## Limbs are drawn along the node's own +Y axis (rotation 0 hangs straight down, a positive
## rotation swings the free end backward, -X), exactly like the player rig. Everything here is
## an exported property, so the art is editable in the Godot inspector. The draw order is the
## scene tree order (children after their parent; `show_behind_parent` for far-side parts),
## never z_index, so overlapping enemies of one EnemyLayer still sort by foot Y.

enum Shape { NONE, POLY, LIMB, DISC, EYE, LINE, FLAME, GLOW }

const LIGHT_DIR: Vector2 = Vector2(-0.55, -0.83)
const EYE_ACCENTS: Dictionary = {&"swarmer": Color(1.0, 0.36, 0.78, 1.0), &"brute": Color(1.0, 0.64, 0.26, 1.0),
	&"spitter": Color(0.82, 1.0, 0.25, 1.0), &"mire_matron": Color(0.82, 1.0, 0.25, 1.0),
	&"shieldbearer": Color(0.45, 0.88, 1.0, 1.0), &"quarry_colossus": Color(1.0, 0.71, 0.28, 1.0)}
const OUTLINE_PAD: float = 3.8
const OUTLINE_MIN: float = 1.9
const GruntAtlas := preload("res://game/presentation/enemies/rig/grunt_part_atlas.gd")
const Batch := preload("res://game/presentation/enemies/rig/enemy_shape_batch.gd")

@export var shape: Shape = Shape.NONE:
	set(value):
		shape = value
		queue_redraw()
@export var color: Color = Color("4d3d6b"):
	set(value):
		color = value
		queue_redraw()
## Light-side edge colour. Alpha 0 draws no rim.
@export var rim: Color = Color(0.0, 0.0, 0.0, 0.0):
	set(value):
		rim = value
		queue_redraw()
## Colour this part turns toward while the boss is enraged (alpha 0 keeps its colour).
@export var hot: Color = Color(0.0, 0.0, 0.0, 0.0):
	set(value):
		hot = value
		queue_redraw()
@export var points: PackedVector2Array = PackedVector2Array():
	set(value):
		points = value
		_fill_triangles = PackedInt32Array()
		_fill_cached = false
		queue_redraw()
## LIMB: drawn length along +Y. FLAME: height.
@export var length: float = 20.0:
	set(value):
		length = value
		queue_redraw()
## LIMB: start width. LINE: stroke width. FLAME: base width.
@export var width: float = 8.0:
	set(value):
		width = value
		queue_redraw()
## LIMB: end width (0 = same as the start width).
@export var width_end: float = 0.0:
	set(value):
		width_end = value
		queue_redraw()
## DISC, EYE and GLOW radius.
@export var radius: float = 6.0:
	set(value):
		radius = value
		queue_redraw()
@export var outlined: bool = true:
	set(value):
		outlined = value
		queue_redraw()
## Drawn only while the boss is enraged, fading in with the enrage blend.
@export var enrage_only: bool = false:
	set(value):
		enrage_only = value
		queue_redraw()
## Extra size factor at full enrage (0.5 = 50 percent bigger).
@export var enrage_grow: float = 0.0:
	set(value):
		enrage_grow = value
		queue_redraw()
## Keep the authored colour regardless of the per-actor tone variation (eyes, fire).
@export var tone_exempt: bool = false:
	set(value):
		tone_exempt = value
		queue_redraw()
## Counted by the idle silhouette (height, HP-bar anchor). Effects switch this off.
@export var in_silhouette: bool = true
## Lets a rig's enemy kind recolour this eye (see EYE_ACCENTS). Off for fixed-colour eyes.
@export var eye_accent_enabled: bool = true

var _rig: EnemyRig
var _rig_checked: bool = false
var _lit_side: float = -1.0
var _grunt_atlas_path: String = ""
var _part_atlas: Texture2D
var _part_atlas_source: Rect2
var _part_atlas_bounds: Rect2
var _part_atlas_hidden: bool = false
## Cached triangulation of `points` for the batched fill (rebuilt when the points change).
var _fill_triangles: PackedInt32Array = PackedInt32Array()
var _fill_cached: bool = false
var _warned_degenerate: bool = false


func _init() -> void:
	# Small discs are drawn from one mip-mapped texture; see EnemyShapeBatch.
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS


func _enter_tree() -> void:
	_rig = null
	_rig_checked = false
	_grunt_atlas_path = ""


func rig() -> EnemyRig:
	if not _rig_checked:
		var cursor: Node = get_parent()
		while cursor != null and not (cursor is EnemyRig):
			cursor = cursor.get_parent()
		_rig = cursor as EnemyRig
		_rig_checked = true
	return _rig


func _detail() -> int:
	var r: EnemyRig = rig()
	return r.detail if r != null else 0


## Outline feather: only at full detail; a near-black outline loses nothing visible without it.
func _feather() -> float:
	return Batch.FEATHER if _detail() == 0 else 0.0


func _enrage() -> float:
	var r: EnemyRig = rig()
	return r.enrage if r != null else 0.0


func _shade(c: Color) -> Color:
	var r: EnemyRig = rig()
	if tone_exempt:
		return c if r == null else c.lerp(Color(1.0, 1.0, 1.0, c.a), r.flash * 0.6)
	return c if r == null else r.shade(c)


func _tint() -> Color:
	var base: Color = color
	if hot.a > 0.0:
		base = base.lerp(Color(hot.r, hot.g, hot.b, color.a), _enrage())
	return base


func _scale_factor() -> float:
	return 1.0 + enrage_grow * _enrage()


## Draw replacement art at the original joint without changing the rig or its bounds.
func set_part_atlas(texture: Texture2D, source: Rect2 = Rect2(), bounds: Rect2 = Rect2(), hide_painter: bool = false) -> void:
	_part_atlas = texture
	_part_atlas_source = source
	_part_atlas_bounds = bounds
	_part_atlas_hidden = hide_painter
	queue_redraw()


func has_part_atlas() -> bool:
	return _part_atlas != null or _part_atlas_hidden


func _draw() -> void:
	if shape == Shape.NONE or _part_atlas_hidden:
		return
	if _part_atlas != null:
		var r := rig()
		var brightness := 1.0 + r.flash * 0.8 if r != null else 1.0
		draw_texture_rect_region(_part_atlas, _part_atlas_bounds, _part_atlas_source,
			Color(brightness, brightness, brightness), false, true)
		return
	if GruntAtlas.try_load() and _draw_grunt_atlas():
		return
	var enr: float = _enrage()
	var fade: float = 1.0
	if enrage_only:
		fade = clampf(enr * 1.4, 0.0, 1.0)
		if fade <= 0.001:
			return
	var k: float = _scale_factor()
	if k != 1.0:
		draw_set_transform(Vector2.ZERO, 0.0, Vector2(k, k))
	var col: Color = _tint()
	col.a *= fade
	match shape:
		Shape.POLY:
			_draw_poly(col, fade)
		Shape.LIMB:
			_draw_limb(col, fade)
		Shape.DISC:
			_draw_disc(col, fade)
		Shape.EYE:
			_draw_eye(col, fade)
		Shape.LINE:
			_draw_line(col)
		Shape.FLAME:
			_draw_flame(col, fade)
		Shape.GLOW:
			_draw_glow(col)


func _draw_grunt_atlas() -> bool:
	var r: EnemyRig = rig()
	# Keep the original procedural hit flash and every non-Grunt untouched.
	if r == null or r.enemy_id != &"grunt" or r.flash != 0.0 or r.enrage != 0.0:
		return false
	if _grunt_atlas_path.is_empty():
		_grunt_atlas_path = String(r.get_path_to(self))
	var side: int = int(_lit_side) if shape == Shape.LIMB and rim.a > 0.0 else 0
	return GruntAtlas.draw_part(self,GruntAtlas.key(_grunt_atlas_path,r.tone,r.hue,side))


# --- drawing -------------------------------------------------------------------------------------
func _outline() -> Color:
	var r: EnemyRig = rig()
	return VoidTokens.OUTLINE if r == null else VoidTokens.OUTLINE.lerp(Color.WHITE, r.flash * 0.85)


func _rim_color(fade: float) -> Color:
	var c: Color = rim
	if hot.a > 0.0 and rim.a > 0.0:
		c = rim.lerp(Color(hot.r, hot.g, hot.b, rim.a).lightened(0.15), _enrage())
	c.a *= fade * 0.7
	return _shade(c)


func _fill_polygon(points_in: PackedVector2Array, color_in: Color) -> void:
	if points_in.size() < 3:
		return
	if points_in == points:
		if not _fill_cached:
			_fill_triangles = Batch.triangulate(points)
			_fill_cached = true
			_warn_if_degenerate(_fill_triangles)
		Batch.fill(self, points, _fill_triangles, color_in)
	else:
		var triangles := Batch.triangulate(points_in)
		_warn_if_degenerate(triangles)
		Batch.fill(self, points_in, triangles, color_in)


## One warning per part when a polygon with enough points cannot be triangulated (it draws nothing).
func _warn_if_degenerate(triangles: PackedInt32Array) -> void:
	if triangles.is_empty() and not _warned_degenerate:
		_warned_degenerate = true
		push_warning("EnemyPart '%s': polygon could not be triangulated and will not be filled" % name)


func _draw_poly(col: Color, fade: float) -> void:
	if points.size() < 3:
		return
	_fill_polygon(points, _shade(col))
	if outlined:
		Batch.stroke(self, points, true, _poly_pad(), _shade_outline(fade), _feather())
	if rim.a <= 0.0 or _detail() >= 2:
		return
	var area: float = 0.0
	for i in points.size():
		var a: Vector2 = points[i]
		var b: Vector2 = points[(i + 1) % points.size()]
		area += a.x * b.y - b.x * a.y
	var sign_dir: float = 1.0 if area > 0.0 else -1.0
	var rc: Color = _rim_color(fade)
	for i in points.size():
		var a: Vector2 = points[i]
		var b: Vector2 = points[(i + 1) % points.size()]
		var e: Vector2 = b - a
		if e.length() < 1.5:
			continue
		var n: Vector2 = Vector2(e.y, -e.x).normalized() * -sign_dir
		if n.dot(LIGHT_DIR) > 0.3:
			var inset: Vector2 = -n * 1.4
			Batch.stroke(self, PackedVector2Array([a + inset, b + inset]), false, 1.3, rc, _feather())


func _poly_pad() -> float:
	var box := Rect2(points[0], Vector2.ZERO)
	for p: Vector2 in points:
		box = box.expand(p)
	return clampf(minf(box.size.x, box.size.y) * 0.2, OUTLINE_MIN, OUTLINE_PAD)


func _shade_outline(fade: float) -> Color:
	var c: Color = _outline()
	c.a *= fade
	return c


func _draw_limb(col: Color, fade: float) -> void:
	var w0: float = width
	var w1: float = width_end if width_end > 0.0 else width
	var a: Vector2 = Vector2.ZERO
	var b: Vector2 = Vector2(0.0, length)
	var fill: Color = _shade(col)
	if outlined:
		var oc: Color = _shade_outline(fade)
		var pad: float = clampf(minf(w0, w1) * 0.5, OUTLINE_MIN, OUTLINE_PAD)
		_capsule_quad(w0 + pad, w1 + pad, oc)
		Batch.disc(self, a, (w0 + pad) * 0.5, oc)
		Batch.disc(self, b, (w1 + pad) * 0.5, oc)
	_capsule_quad(w0, w1, fill)
	Batch.disc(self, a, w0 * 0.5, fill)
	Batch.disc(self, b, w1 * 0.5, fill)
	if rim.a > 0.0 and _detail() < 2:
		var rc: Color = _rim_color(fade)
		var side: float = _lit_side
		var off: float = side * minf(w0, w1) * 0.3
		Batch.stroke(self, PackedVector2Array([Vector2(off, 0.0), Vector2(off, length)]), false, maxf(1.0, minf(w0, w1) * 0.13), rc, _feather())


func _capsule_quad(w0: float, w1: float, color_in: Color) -> void:
	Batch.quad(self, Vector2(w0 * 0.5, 0.0), Vector2(w1 * 0.5, length), Vector2(-w1 * 0.5, length), Vector2(-w0 * 0.5, 0.0), color_in)


func _draw_disc(col: Color, fade: float) -> void:
	if outlined:
		Batch.disc(self, Vector2.ZERO, radius + clampf(radius * 0.4, OUTLINE_MIN, OUTLINE_PAD) * 0.5, _shade_outline(fade))
	Batch.disc(self, Vector2.ZERO, radius, _shade(col))
	if rim.a > 0.0 and _detail() < 2:
		var arc := PackedVector2Array()
		for i in 13:
			var angle: float = lerpf(-2.9, -1.0, float(i) / 12.0)
			arc.append(Vector2(cos(angle), sin(angle)) * (radius - 0.8))
		Batch.stroke(self, arc, false, maxf(1.2, radius * 0.15), _rim_color(fade), _feather())


func _draw_line(col: Color) -> void:
	if points.size() >= 2:
		Batch.stroke(self, points, false, width, _shade(col), _feather())


func _draw_flame(col: Color, fade: float) -> void:
	var w: float = width
	var h: float = length
	var outer := PackedVector2Array([
		Vector2(-w * 0.35, 0.0), Vector2(-w * 0.95, -h * 0.18), Vector2(-w * 0.75, -h * 0.42), Vector2(-w * 0.5, -h * 0.66),
		Vector2(-w * 0.08, -h * 0.86), Vector2(w * 0.1, -h), Vector2(w * 0.3, -h * 0.74), Vector2(w * 0.8, -h * 0.5),
		Vector2(w * 0.9, -h * 0.22), Vector2(w * 0.35, 0.0),
	])
	_fill_polygon(outer, col)
	var inner_col: Color = rim if rim.a > 0.0 else Color(1.0, 0.85, 0.5, 0.7)
	inner_col.a *= fade
	var inner := PackedVector2Array([
		Vector2(-w * 0.2, 0.0), Vector2(-w * 0.5, -h * 0.18), Vector2(-w * 0.25, -h * 0.42), Vector2(0.0, -h * 0.62),
		Vector2(w * 0.22, -h * 0.4), Vector2(w * 0.45, -h * 0.18), Vector2(w * 0.2, 0.0),
	])
	_fill_polygon(inner, inner_col)


func _draw_glow(col: Color) -> void:
	# Fewer, stronger rings at lower detail keep the same centre intensity (~0.9 coverage).
	var rings: int = 9 if _detail() == 0 else 4
	var ring_alpha: float = 0.22 if _detail() == 0 else 0.45
	for i in rings:
		var f: float = float(rings - i) / float(rings)
		Batch.disc(self, Vector2.ZERO, radius * (0.2 + 0.8 * f), Color(col.r, col.g, col.b, col.a * ring_alpha))


## Eye colour before the hit flash: the kind accent blended toward `hot` by the enrage amount.
func eye_base_colour(eye_col: Color) -> Color:
	var rig_node: EnemyRig = rig()
	# Kind accent so a crowd reads by type: imps burn hot pink, brutes smoulder amber. The accent is
	# the calm colour; the part's own `hot` enrage tint still takes over as the rig enrages.
	if rig_node != null and eye_accent_enabled:
		var accent: Color = EYE_ACCENTS.get(rig_node.enemy_id, Color(0.0, 0.0, 0.0, 0.0))
		if accent.a > 0.0:
			eye_col = accent
			if hot.a > 0.0:
				eye_col = accent.lerp(Color(hot.r, hot.g, hot.b, accent.a), rig_node.enrage)
	return eye_col


func _draw_eye(eye_col: Color, fade: float) -> void:
	var rig_node: EnemyRig = rig()
	eye_col = eye_base_colour(eye_col)
	if rig_node != null and rig_node.flash > 0.0:
		eye_col = eye_col.lerp(Color.WHITE, rig_node.flash * 0.6)
	eye_col.a = fade
	var r: float = radius
	var level: int = _detail()
	# One halo at reduced detail, none in a dense crowd; the core, rim and highlight always draw.
	if level == 0:
		Batch.disc(self, Vector2.ZERO, r * 2.8, Color(eye_col.r, eye_col.g, eye_col.b, 0.10 * fade))
		Batch.disc(self, Vector2.ZERO, r * 1.8, Color(eye_col.r, eye_col.g, eye_col.b, 0.22 * fade))
	elif level == 1:
		Batch.disc(self, Vector2.ZERO, r * 2.1, Color(eye_col.r, eye_col.g, eye_col.b, 0.2 * fade))
	Batch.disc(self, Vector2.ZERO, r + 1.2, Color(VoidTokens.OUTLINE.r, VoidTokens.OUTLINE.g, VoidTokens.OUTLINE.b, fade))
	Batch.disc(self, Vector2.ZERO, r, eye_col)
	Batch.disc(self, Vector2.ZERO, r * 0.52, Color(1.0, 1.0, 1.0, 0.92 * fade).lerp(eye_col, 0.25))


## Local-space points that bound this part's art (silhouette measurement).
func bounds_points() -> PackedVector2Array:
	var out := PackedVector2Array()
	match shape:
		Shape.POLY, Shape.LINE:
			out.append_array(points)
		Shape.LIMB:
			var w0: float = width
			var w1: float = width_end if width_end > 0.0 else width
			out.append(Vector2(-w0 * 0.5, -w0 * 0.5))
			out.append(Vector2(w0 * 0.5, -w0 * 0.5))
			out.append(Vector2(-w1 * 0.5, length + w1 * 0.5))
			out.append(Vector2(w1 * 0.5, length + w1 * 0.5))
		Shape.DISC, Shape.EYE, Shape.GLOW:
			out.append(Vector2(-radius, -radius))
			out.append(Vector2(radius, radius))
		Shape.FLAME:
			out.append(Vector2(-width, 0.0))
			out.append(Vector2(width, -length))
	return out


## Re-evaluates which side of a limb faces the light (the limb swings through the pose) and
## redraws only when it flips.
func update_light(to_rig: Transform2D) -> void:
	if shape != Shape.LIMB or rim.a <= 0.0:
		return
	var axis: Vector2 = to_rig.basis_xform(Vector2.RIGHT).normalized()
	var side: float = 1.0 if axis.dot(LIGHT_DIR) >= 0.0 else -1.0
	if side != _lit_side:
		_lit_side = side
		queue_redraw()
