extends Control
## A symbolic, normalized footprint. This view never executes the skill or samples combat.
## Uses leftover detail space, so reading the effect and unlocking always take priority.
const Glyphs = preload("res://game/presentation/ui/icons/skill_glyphs.gd")
const Widgets = preload("res://game/presentation/ui/shared/ui_widgets.gd")

var _widgets: Widgets
var _icon: Texture2D
var _shape: Dictionary
var _at_source := true
var _target_count := 0
var _color: Color
var _progress := 1.0
var _pulse: Tween


func _init(widgets: Widgets) -> void:
	_widgets = widgets
	name = "SkillDiagram"
	size_flags_vertical = SIZE_EXPAND_FILL
	size_flags_horizontal = SIZE_EXPAND_FILL
	mouse_filter = MOUSE_FILTER_PASS
	clip_contents = true


## Whether the skill, or the active a capstone upgrades, has a footprint on the ground.
static func has_area(id: StringName) -> bool:
	var node := V101SkillCatalog.find(id) if id != &"" else null
	if node == null:
		return false
	var source := node.capstone_target_skill_id if node.kind == SkillNodeDef.CAPSTONE else id
	return not (V101SkillCombatCatalog.definition(source).get("shape", {}) as Dictionary).is_empty()


func preview(id: StringName, learned: Dictionary = {}) -> void:
	var node := V101SkillCatalog.find(id) if id != &"" else null
	visible = node != null
	if not visible:
		return
	_icon = Glyphs.texture(id)
	var capstone := node.kind == SkillNodeDef.CAPSTONE
	var source := node.capstone_target_skill_id if capstone else id
	var row := V101SkillCombatCatalog.definition(source)
	_shape = row.get("shape", {})
	_target_count = mini(3, int(row.get("max_targets", 0)))
	_at_source = row.get("center_source", true)
	var upgrade := V101SkillCombatCatalog.upgrade_for_skill(source) if capstone else V101SkillCombatCatalog.learned_upgrade(source, learned)
	if upgrade.has("radius"):
		_shape["radius"] = upgrade.radius
	_color = Color("#c497f0") if capstone else (
		Color("#56d2ea") if node.kind == SkillNodeDef.ACTIVE else VoidTokens.GOLD_BRIGHT)
	replay()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		replay()
		accept_event()


func replay() -> void:
	if _pulse != null and _pulse.is_valid():
		_pulse.kill()
	if _widgets.reduced_skill_effects:
		mouse_default_cursor_shape = CURSOR_ARROW
		tooltip_text = ""
		_animate(1.0)
		return
	mouse_default_cursor_shape = CURSOR_POINTING_HAND
	tooltip_text = "Illustration only · Click to replay"
	_pulse = create_tween()
	_pulse.tween_method(_animate, 0.0, 1.0, 0.95).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


func _animate(value: float) -> void:
	_progress = value
	queue_redraw()


func _draw() -> void:
	if size.y < 64 or _icon == null:
		return
	var h := minf(size.y - 6, 170.0)
	# Right under the text; spare height stays below.
	var panel := Rect2(0, 0, size.x, h)
	draw_rect(panel, Color("#0a111d"))
	draw_line(panel.position, panel.position + Vector2(size.x, 0), Color(_color, 0.45))
	var mid := panel.get_center()
	var r := minf(h * 0.37, size.x * 0.19)
	var kind: int = _shape.get("kind", -1)
	var forward := kind in [ImpactShape.Kind.LINE, ImpactShape.Kind.CONE]
	var origin := mid if _at_source and not forward else mid - Vector2(size.x * 0.24, 0)
	var radius := r * lerpf(0.60, 1.0, _progress)
	var center := origin if _at_source else mid + Vector2(size.x * 0.13, 0)
	var light := _color.lightened(0.2)
	var wash := Color(_color, 0.15)
	# Muted range rings sit behind the moving footprint, with sample targets
	# inside it. Their number is illustrative and bounded by the skill's cap.
	for band in [0.6, 1.0, 1.3]:
		draw_arc(center, float(band) * r, 0.0, TAU, 64, Color(_color, 0.12), 1.0, true)
	if forward:
		var reach := minf(size.x * 0.5, h * 1.2) * lerpf(0.60, 1.0, _progress)
		if kind == ImpactShape.Kind.LINE:
			var width: float = reach * _shape.width / _shape.range_units
			var strip := Rect2(origin - Vector2(0, width * 0.5), Vector2(reach, width))
			draw_rect(strip, wash)
			draw_rect(strip, light, false, 2.0)
			for i in _target_count:
				_marker(origin + Vector2(reach * (0.87 - i * 0.19), 0))
		else:
			var half_angle := deg_to_rad(float(_shape.angle_degrees)) * 0.5
			reach = minf(reach, radius / sin(half_angle))
			var arc := PackedVector2Array([origin])
			for i in 25:
				arc.append(origin + Vector2.RIGHT.rotated(lerpf(-half_angle, half_angle, i / 24.0)) * reach)
			draw_colored_polygon(arc, wash)
			arc.append(origin)
			draw_polyline(arc, light, 2.0, true)
			for i in _target_count:
				var offset := (i - (_target_count - 1) * 0.5) * half_angle * 0.62
				_marker(origin + Vector2.RIGHT.rotated(offset) * reach * 0.8)
	else:
		if not _at_source:
			draw_dashed_line(origin, center, Color(light, 0.55), 2.0, 5.0)
		draw_circle(center, radius, wash)
		draw_arc(center, radius, 0.0, TAU, 64, light, 2.0, true)
		if kind == ImpactShape.Kind.RING:
			var inner: float = radius * _shape.inner_radius / _shape.radius
			draw_circle(center, inner, Color("#0a111d"))
			draw_arc(center, inner, 0.0, TAU, 48, light, 1.5, true)
		for i in _target_count:
			var angle := -0.35 + TAU * i / _target_count
			_marker(center + Vector2.RIGHT.rotated(angle) * radius * 0.78)
	var side := minf(r * (0.68 if _target_count else 1.0), 58.0)
	draw_texture_rect(_icon, Rect2(origin - Vector2.ONE * side * 0.5, Vector2.ONE * side), false)
	var font := get_theme_default_font()
	draw_string(font, panel.position + Vector2(8, 17), tr("Skill preview"), HORIZONTAL_ALIGNMENT_LEFT,
		size.x * 0.45, 14, VoidTokens.INK_MUTED)
	if not _widgets.reduced_skill_effects:
		draw_string(font, panel.end - Vector2(82, 7), tr("Replay"), HORIZONTAL_ALIGNMENT_RIGHT,
			74, 14, light)


func _marker(at: Vector2) -> void:
	var radius := 3.5 + sin(_progress * PI) * 2.0
	draw_circle(at, radius + 1.5, VoidTokens.STONE_DEEP)
	draw_circle(at, radius, VoidTokens.DANGER)
