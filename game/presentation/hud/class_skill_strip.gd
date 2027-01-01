extends HBoxContainer
## W3-13: class resource bar and the class-active squares. Read only: it shows the
## `class_resource` and `class_slots` read models and issues no command. Hidden while there is
## no resource pool. Amounts are hundredths of a point; cooldowns are simulation ticks.

const Model = preload("res://game/presentation/screens/skill_build/skill_build_model.gd")
const CooldownModel = preload("res://game/presentation/hud/skill_cooldown_model.gd")
const Style = preload("res://game/presentation/hud/hud_style.gd")
const Glyphs = preload("res://game/presentation/ui/icons/skill_glyphs.gd")
const SkillBtn = preload("res://game/presentation/hud/skill_button.gd")

const SLOT_COUNT: int = 2
const READY: StringName = &"ready"
const COOLDOWN: StringName = &"cooldown"
const NO_RESOURCE: StringName = &"no_resource"
const WAITING: StringName = &"waiting"
const EMPTY: StringName = &"empty"

const TILE_SIZE := Vector2(72.0, 72.0)
const EMPTY_SIZE := Vector2(44.0, 44.0)
const ICON_EXTENT: float = 48.0
## The resource row's own width while it is not docked above the skill bar.
const BAR_WIDTH: float = 120.0
const RESOURCE_HEIGHT: float = 20.0
const COOLDOWN_FILL := Color("8cb5ef")
const INACTIVE_ICON := Color(0.63, 0.68, 0.76)
## Bar fill per resource id of the read model; an unlisted id keeps the Rage red. Focus and
## Energy take hues the health bar never uses (violet and pink).
const FILL: Dictionary = {"rage": VoidTokens.DANGER, "focus": Color("a98bff"),
	"mana": VoidTokens.MAGE_ACCENT, "chi": VoidTokens.MAGE_GLOW, "energy": Color("e87fc4")}


## One class slot: a square with the skill icon and its cooldown, or a small "+" while empty. The
## name and the cost are in the tooltip (V101-D119); the cost shows only while it cannot be paid.
class Tile extends Control:
	var view: Dictionary = {}
	var icon: Texture2D
	var number: int = 0

	func _init() -> void:
		texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		custom_minimum_size = TILE_SIZE
		size_flags_vertical = Control.SIZE_SHRINK_CENTER
		clip_contents = true # The sweep is a circle wedge cut to the square.
		focus_mode = Control.FOCUS_NONE
		mouse_filter = Control.MOUSE_FILTER_PASS

	func show_view(next: Dictionary) -> void:
		if next == view:
			return
		var skill_id: StringName = next["skill_id"]
		if skill_id != view.get("skill_id", &""):
			icon = Glyphs.texture(skill_id) if skill_id != &"" else null
		view = next
		var wanted := EMPTY_SIZE if next["state"] == EMPTY else TILE_SIZE
		if custom_minimum_size != wanted:
			custom_minimum_size = wanted
		if tooltip_text != next["tip"]:
			tooltip_text = next["tip"]
		queue_redraw()

	func _notification(what: int) -> void:
		if what == NOTIFICATION_TRANSLATION_CHANGED:
			queue_redraw()

	func _draw() -> void:
		if view.is_empty():
			return
		var state: StringName = view["state"]
		var area := Rect2(Vector2.ZERO, size)
		if state == EMPTY:
			draw_style_box(Style.tile_plate(&"normal"), area)
			var centre := size * 0.5
			draw_line(centre - Vector2(9.0, 0.0), centre + Vector2(9.0, 0.0), VoidTokens.INK_MUTED, 3.0)
			draw_line(centre - Vector2(0.0, 9.0), centre + Vector2(0.0, 9.0), VoidTokens.INK_MUTED, 3.0)
			return
		draw_style_box(Style.tile_plate(&"active" if state == READY else &"normal"), area)
		if icon != null:
			draw_texture_rect(icon, Rect2((size - Vector2.ONE * ICON_EXTENT) * 0.5, Vector2.ONE * ICON_EXTENT),
				false, Color.WHITE if state == READY else INACTIVE_ICON)
		if state == COOLDOWN and view["fraction"] > 0.0:
			var points := SkillBtn.wedge(view["fraction"])
			for index: int in points.size():
				points[index] = size * 0.5 + points[index] * size.x
			draw_colored_polygon(points, Style.SWEEP)
			draw_rect(area.grow(-1.5), COOLDOWN_FILL, false, 2.0)
		var font := get_theme_default_font()
		var badge := Rect2(Vector2.ZERO, SkillBtn.KEY_SIZE)
		draw_style_box(Style.pill(), badge)
		draw_string(font, Vector2(0.0, 13.0), str(number), HORIZONTAL_ALIGNMENT_CENTER, badge.size.x,
			Style.FONT_KEY, VoidTokens.INK)
		if not view["affordable"]:
			var cost := str(view["cost"]).get_slice(" ", 0)
			var plate := Rect2(size.x * 0.5 - 17.0, size.y - 19.0, 34.0, 17.0)
			draw_style_box(Style.pill(), plate)
			draw_string(font, plate.position + Vector2(0.0, 13.0), cost, HORIZONTAL_ALIGNMENT_CENTER,
				plate.size.x, VoidTokens.FONT_MIN, VoidTokens.DANGER)


var tiles: Array[Tile] = []
var name_label: Label
var amount_label: Label
var bar: ProgressBar
## The rage bar with its caption; the skill bar moves it above its squares.
var resource_row: Control
var _fill := StyleBoxFlat.new()
var _seen_resource: Dictionary = {}
var _seen_slots: Array = []


func _init() -> void:
	name = "ClassSkillStrip"
	add_theme_constant_override("separation", 8)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size_flags_vertical = Control.SIZE_SHRINK_CENTER
	visible = false
	resource_row = Control.new()
	resource_row.name = "ClassResource"
	resource_row.custom_minimum_size = Vector2(BAR_WIDTH, RESOURCE_HEIGHT)
	resource_row.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	resource_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	resource_row.visible = false
	add_child(resource_row)
	bar = ProgressBar.new()
	bar.name = "ResourceBar"
	bar.show_percentage = false
	bar.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fill.set_corner_radius_all(6)
	bar.add_theme_stylebox_override("fill", _fill)
	resource_row.add_child(bar)
	name_label = _caption("ResourceName", HORIZONTAL_ALIGNMENT_LEFT)
	amount_label = _caption("ResourceAmount", HORIZONTAL_ALIGNMENT_RIGHT)
	for index: int in SLOT_COUNT:
		_add_tile(index)


func _add_tile(index: int) -> void:
	var tile := Tile.new()
	tile.name = "ClassSlot%d" % (index + 1)
	tile.number = index + 1
	add_child(tile)
	tiles.append(tile)


## Text over the bar, outlined so it reads on both the fill and the empty track.
func _caption(node_name: String, alignment: HorizontalAlignment) -> Label:
	var label := Label.new()
	label.name = node_name
	label.horizontal_alignment = alignment
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size", VoidTokens.FONT_MIN)
	label.add_theme_color_override("font_color", VoidTokens.INK)
	label.add_theme_color_override("font_outline_color", Color(0.04, 0.05, 0.08))
	label.add_theme_constant_override("outline_size", 6)
	label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	label.offset_left = 6.0
	label.offset_right = -6.0
	resource_row.add_child(label)
	return label


## `class_resource` is {id, amount_x100, capacity_x100}; `class_slots` lists
## {skill_id, cost_x100, cooldown_remaining, cooldown_total, ready} in slot order.
## Safe to call every frame: unchanged inputs return at once. The starting state (no pool, no
## slots) is the hidden strip.
func show_state(class_resource: Dictionary, class_slots: Array) -> void:
	var resource_changed := class_resource != _seen_resource
	var slots_changed := class_slots != _seen_slots
	if not resource_changed and not slots_changed and not tiles[0].view.is_empty():
		return
	visible = not class_resource.is_empty()
	resource_row.visible = visible
	if not visible:
		_seen_resource = {}
		_seen_slots = []
		return
	var amount := int(class_resource.get("amount_x100", 0))
	var resource_id := String(class_resource.get("id", ""))
	var identity_changed: bool = _seen_resource.is_empty() or resource_id != _seen_resource.get("id")
	if resource_changed:
		var capacity := int(class_resource.get("capacity_x100", 0))
		if identity_changed:
			name_label.text = "%s  ·  AUTO" % resource_id.to_upper()
			_fill.bg_color = FILL.get(resource_id, VoidTokens.DANGER)
		@warning_ignore("integer_division")
		var caption := "%d / %d" % [amount / 100, capacity / 100]
		if amount_label.text != caption:
			amount_label.text = caption
		bar.max_value = maxi(1, capacity)
		bar.value = amount
		_seen_resource = class_resource.duplicate()
	for index: int in SLOT_COUNT:
		var tile := tiles[index]
		var slot: Dictionary = class_slots[index] if index < class_slots.size() else {}
		var old: Dictionary = _seen_slots[index] if index < _seen_slots.size() else {}
		# Resource changes only affect a tile across its affordability threshold.
		var affordable := amount >= int(slot.get("cost_x100", 0))
		if identity_changed or slot != old or affordable != tile.view.get("affordable"):
			tile.show_view(_slot_view(index, class_slots, amount, resource_id.capitalize()))
	if slots_changed:
		_seen_slots = class_slots.duplicate(true)


## Pure projection of the two read models.
static func view(class_resource: Dictionary, class_slots: Array) -> Dictionary:
	if class_resource.is_empty():
		return {"visible": false}
	var amount_x100 := int(class_resource.get("amount_x100", 0))
	var capacity_x100 := int(class_resource.get("capacity_x100", 0))
	var resource_name := String(class_resource.get("id", "")).capitalize()
	var slots: Array[Dictionary] = []
	for index: int in SLOT_COUNT:
		slots.append(_slot_view(index, class_slots, amount_x100, resource_name))
	@warning_ignore("integer_division")
	return {"visible": true, "name": resource_name.to_upper(), "amount": amount_x100 / 100,
		"capacity": capacity_x100 / 100, "amount_x100": amount_x100, "capacity_x100": capacity_x100,
		"color": FILL.get(String(class_resource.get("id", "")), VoidTokens.DANGER), "slots": slots}


static func _slot_view(index: int, class_slots: Array, amount_x100: int, resource_name: String) -> Dictionary:
	if index >= class_slots.size():
		return {"skill_id": &"", "state": EMPTY, "name": "Slot %d" % (index + 1), "detail": "Empty", "cost": "Menu › Skill Build",
			"fraction": 0.0, "affordable": true, "tip": "Equip Slot %d in Menu › Skill Build" % (index + 1)}
	var slot: Dictionary = class_slots[index]
	var skill_id := StringName(String(slot.get("skill_id", "")))
	var skill := Model.skill_name(skill_id)
	var cost_x100 := int(slot.get("cost_x100", 0))
	var remaining := int(slot.get("cooldown_remaining", 0))
	var total := int(slot.get("cooldown_total", 0))
	var affordable := amount_x100 >= cost_x100
	var state := READY
	var detail := "Ready"
	var fraction := 0.0
	if remaining > 0:
		state = COOLDOWN
		detail = ""
		fraction = clampf(float(remaining) / float(maxi(1, total)), 0.0, 1.0)
	elif not affordable:
		state = NO_RESOURCE
		detail = "Not enough %s" % resource_name
	elif not bool(slot.get("ready", false)):
		state = WAITING
		detail = "Waiting"
	@warning_ignore("integer_division")
	var cost := "%d %s" % [cost_x100 / 100, resource_name]
	return {"skill_id": skill_id, "state": state, "name": skill, "detail": detail, "cost": cost, "fraction": fraction,
		"affordable": affordable, "tip": "%s\nAuto-cast · Slot %d · %s" % [skill, index + 1, cost]}
