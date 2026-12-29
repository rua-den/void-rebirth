extends RefCounted
## How an elite looks: a ground ring under the feet and a name plate with an affix icon over
## the health bar. Colour is never the only cue: each affix has its own icon shape and name.

const Batch := preload("res://game/presentation/enemies/rig/enemy_shape_batch.gd")

const FONT_SIZE: int = 15
const ICON: float = 18.0
const PAD: float = 4.0
const PLATE_HEIGHT: float = 21.0
const ACCENTS: Dictionary = {&"rift": Color("d1b6ee"), &"rust_skirmisher": Color("69fadd"),
	&"forge_breaker": Color("ff965c"), &"hasted": Color(1.0, 0.86, 0.18), &"armored": Color(0.45, 0.82, 1.0),
	&"vampiric": Color(1.0, 0.24, 0.32), &"volatile": Color(0.92, 0.45, 1.0)}
const MINIBOSS_COLOR := Color(1.0, 0.72, 0.34)
const DARK: Color = Color(0.02, 0.01, 0.04, 0.92)


static func accent(affix: StringName) -> Color:
	return ACCENTS.get(affix, Color.WHITE)


## `canvas` must use the batched texture filter. `strength` fades with a dying body.
static func draw_aura(canvas: CanvasItem, shadow: Vector2, affix: StringName, strength: float) -> void:
	var color := accent(affix)
	var radius := Vector2(shadow.x * 1.75, shadow.y * 1.9)
	Batch.ellipse(canvas, Vector2.ZERO, radius.x, radius.y, Color(color.r, color.g, color.b, 0.26 * strength))
	var ring := PackedVector2Array()
	for i: int in 24:
		var angle: float = TAU * i / 24.0
		ring.append(Vector2(cos(angle) * radius.x, sin(angle) * radius.y))
	Batch.stroke(canvas, ring, true, 7.0, Color(DARK.r, DARK.g, DARK.b, 0.8 * strength))
	Batch.stroke(canvas, ring, true, 3.5, Color(color.r, color.g, color.b, strength))


static func plate_rect(bar: Rect2, label: String) -> Rect2:
	var text := ThemeDB.fallback_font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1.0, FONT_SIZE).x
	var width: float = ICON + text + PAD * 3.0
	return Rect2(bar.get_center().x - width * 0.5, bar.position.y - PLATE_HEIGHT - 4.0, width, PLATE_HEIGHT)


static func draw_plate(canvas: CanvasItem, bar: Rect2, affix: StringName, label: String) -> void:
	var color := MINIBOSS_COLOR if affix == &"miniboss" else accent(affix)
	var frame := bar.grow(3.0)
	canvas.draw_rect(frame, color, false, 2.0)
	label = canvas.tr(label)
	var plate := plate_rect(bar, label)
	canvas.draw_rect(plate.grow(1.5), color)
	canvas.draw_rect(plate, DARK)
	_draw_icon(canvas, Vector2(plate.position.x + PAD + ICON * 0.5, plate.get_center().y), affix, color)
	canvas.draw_string(ThemeDB.fallback_font, Vector2(plate.position.x + PAD * 2.0 + ICON, plate.end.y - 5.0),
		label, HORIZONTAL_ALIGNMENT_LEFT, -1.0, FONT_SIZE, Color.WHITE)


static func _draw_icon(canvas: CanvasItem, at: Vector2, affix: StringName, color: Color) -> void:
	var half: float = ICON * 0.5
	if affix == &"miniboss":
		# A crown, not an elite-affix marker.
		var crown := PackedVector2Array([at + Vector2(-8, -4), at + Vector2(-3, 0),
			at + Vector2(0, -6), at + Vector2(3, 0), at + Vector2(8, -4),
			at + Vector2(6, 5), at + Vector2(-6, 5)])
		canvas.draw_colored_polygon(crown, color)
	elif affix == &"rift":
		var opening := PackedVector2Array([at + Vector2(0, -7), at + Vector2(6, 0),
			at + Vector2(0, 7), at + Vector2(-6, 0)])
		Batch.stroke(canvas, opening, true, 2.0, color)
	elif affix == &"rust_skirmisher":
		# Swept wing with a cutout and two speed lines.
		Batch.triangle(canvas, at + Vector2(-8, -4), at + Vector2(8, -7), at + Vector2(-1, 1), color)
		Batch.triangle(canvas, at + Vector2(-5, 8), at + Vector2(8, -7), at + Vector2(3, 4), color)
		for y: int in [1, 4]:
			canvas.draw_line(at + Vector2(-9, y), at + Vector2(-4, y), color, 1.5)
	elif affix == &"forge_breaker":
		# Heavy hammer with a short grip.
		canvas.draw_rect(Rect2(at + Vector2(-8, -8), Vector2(16, 7)), color)
		canvas.draw_line(at + Vector2(0, -1), at + Vector2(0, 8), color, 3.5)
		canvas.draw_line(at + Vector2(-3, 7), at + Vector2(3, 7), color, 2.0)
	elif affix == &"hasted":
		# Double chevron: speed.
		for offset: float in [-5.0, 3.0]:
			var tip := at + Vector2(offset + 5.0, 0.0)
			Batch.stroke(canvas, PackedVector2Array([tip + Vector2(-6.0, -half + 2.0), tip,
				tip + Vector2(-6.0, half - 2.0)]), false, 3.0, color)
	elif affix == &"armored":
		# Solid shield.
		var top_left := at + Vector2(-half + 2.0, -half + 1.0)
		var top_right := at + Vector2(half - 2.0, -half + 1.0)
		var mid_right := at + Vector2(half - 2.0, 1.0)
		var mid_left := at + Vector2(-half + 2.0, 1.0)
		Batch.quad(canvas, top_left, top_right, mid_right, mid_left, color)
		Batch.triangle(canvas, mid_left, mid_right, at + Vector2(0.0, half), color)
	elif affix == &"vampiric":
		# Blood drop: life taken.
		Batch.disc(canvas, at + Vector2(0.0, 2.0), half - 3.0, color)
		Batch.triangle(canvas, at + Vector2(-half + 3.5, 1.0), at + Vector2(0.0, -half), at + Vector2(half - 3.5, 1.0), color)
	elif affix == &"volatile":
		# Eight-point burst: it goes off.
		for i: int in 8:
			var spoke := Vector2.from_angle(TAU * i / 8.0)
			Batch.triangle(canvas, at + spoke.orthogonal() * 2.5, at + spoke * (half - (0.0 if i % 2 == 0 else 3.0)),
				at - spoke.orthogonal() * 2.5, color)
	else:
		Batch.disc(canvas, at, half - 2.0, color)
