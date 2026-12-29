extends HBoxContainer
## W3-13: class resource bar and the two class-active tiles. Read only: it shows the
## `class_resource` and `class_slots` read models and issues no command. Hidden while there is
## no resource pool. Amounts are hundredths of a point; cooldowns are simulation ticks.

const Model = preload("res://game/presentation/screens/skill_build/skill_build_model.gd")
const CooldownModel = preload("res://game/presentation/hud/skill_cooldown_model.gd")
const Style = preload("res://game/presentation/hud/hud_style.gd")
const Glyphs = preload("res://game/presentation/ui/icons/skill_glyphs.gd")

const SLOT_COUNT: int = 2
const READY: StringName = &"ready"
const COOLDOWN: StringName = &"cooldown"
const NO_RESOURCE: StringName = &"no_resource"
const WAITING: StringName = &"waiting"
const EMPTY: StringName = &"empty"

const TILE_SIZE := Vector2(144.0, 92.0)
const ICON_RECT := Rect2(8.0, 35.0, 38.0, 38.0)
const BAR_WIDTH: float = 112.0
const COOLDOWN_FILL := Color("8cb5ef")
const INACTIVE_ICON := Color(0.63, 0.68, 0.76)
## Bar fill per resource id of the read model; an unlisted id keeps the Rage red. Focus and
## Energy take hues the health bar never uses (violet and pink).
const FILL: Dictionary = {"rage": VoidTokens.DANGER, "focus": Color("a98bff"),
	"mana": VoidTokens.MAGE_ACCENT, "chi": VoidTokens.MAGE_GLOW, "energy": Color("e87fc4")}


class Tile extends Control:
	var view: Dictionary = {}
	var icon: Texture2D
	var _title := TextLine.new()

	func _init() -> void:
		texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		custom_minimum_size = TILE_SIZE
		focus_mode = Control.FOCUS_NONE
		mouse_filter = Control.MOUSE_FILTER_PASS
		_title.alignment = HORIZONTAL_ALIGNMENT_CENTER
		_title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS

	func show_view(next: Dictionary) -> void:
		if next == view:
			return
		var skill_id: StringName = next["skill_id"]
		if skill_id != view.get("skill_id", &""):
			icon = Glyphs.texture(skill_id) if skill_id != &"" else null
		if next["name"] != view.get("name", ""):
			var font := get_theme_default_font()
			var title: String = next["name"]
			_title.clear()
			_title.add_string(title, font, _fit(font, title, 20, TILE_SIZE.x - 12.0, 18))
		view = next
		tooltip_text = next["tip"]
		queue_redraw()

	func _draw() -> void:
		if view.is_empty():
			return
		var state: StringName = view["state"]
		var area := Rect2(Vector2.ZERO, size)
		draw_style_box(Style.tile_plate(&"active" if state == READY else &"normal"), area)
		var font := get_theme_default_font()
		var name_color := VoidTokens.INK_MUTED if state == EMPTY else VoidTokens.INK
		_title.width = size.x - 12.0
		_title.draw(get_canvas_item(), Vector2(6.0, 6.0), name_color)

		var detail_x := 6.0
		if icon != null:
			draw_texture_rect(icon, ICON_RECT, false, Color.WHITE if state == READY else INACTIVE_ICON)
			detail_x = ICON_RECT.end.x + 4.0
		var room := size.x - detail_x - 6.0
		var detail: String = view["detail"]
		var color := VoidTokens.INK_MUTED
		var wanted := 20
		if state == READY:
			color = VoidTokens.GOLD_BRIGHT
		elif state == NO_RESOURCE:
			detail = "Need"
			color = VoidTokens.DANGER
		elif state == COOLDOWN:
			color = VoidTokens.INK
			wanted = 28
			# A draining track leaves the countdown and icon at full contrast.
			var track := Rect2(8.0, size.y - 9.0, size.x - 16.0, 3.0)
			draw_rect(track, Style.TRACK_EMPTY)
			track.size.x *= view["fraction"]
			draw_rect(track, COOLDOWN_FILL)
		draw_string(font, Vector2(detail_x, 55.0), detail, HORIZONTAL_ALIGNMENT_CENTER, room,
			_fit(font, detail, wanted, room), color)
		var cost: String = view["cost"]
		if not cost.is_empty():
			draw_string(font, Vector2(detail_x, 75.0), cost, HORIZONTAL_ALIGNMENT_CENTER, room,
				_fit(font, cost, 16, room), VoidTokens.INK_MUTED if view["affordable"] else VoidTokens.DANGER)

	func _fit(font: Font, text: String, wanted: int, room: float, minimum: int = 14) -> int:
		var font_size := wanted
		while font_size > minimum and font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size).x > room:
			font_size -= 1
		return font_size


var tiles: Array[Tile] = []
var name_label: Label
var amount_label: Label
var bar: ProgressBar
var _fill := StyleBoxFlat.new()
var _seen_resource: Dictionary = {}
var _seen_slots: Array = []


func _init() -> void:
	name = "ClassSkillStrip"
	add_theme_constant_override("separation", 8)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size_flags_vertical = Control.SIZE_SHRINK_CENTER
	visible = false
	var column := VBoxContainer.new()
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.custom_minimum_size.x = BAR_WIDTH
	column.add_theme_constant_override("separation", 2)
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(column)
	name_label = Label.new()
	name_label.name = "ResourceName"
	name_label.theme_type_variation = &"EyebrowLabel"
	name_label.add_theme_font_size_override("font_size", 16)
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(name_label)
	amount_label = Label.new()
	amount_label.name = "ResourceAmount"
	amount_label.theme_type_variation = &"HeadingLabel"
	amount_label.add_theme_font_size_override("font_size", 22)
	amount_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(amount_label)
	bar = ProgressBar.new()
	bar.name = "ResourceBar"
	bar.show_percentage = false
	bar.custom_minimum_size.y = 14.0
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fill.set_corner_radius_all(6)
	bar.add_theme_stylebox_override("fill", _fill)
	column.add_child(bar)
	var auto_badge := PanelContainer.new()
	auto_badge.name = "AutoMode"
	auto_badge.custom_minimum_size.x = 84.0
	auto_badge.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	auto_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	auto_badge.add_theme_stylebox_override("panel", Style.pill())
	column.add_child(auto_badge)
	var auto_label := Label.new()
	auto_label.text = "AUTO-CAST"
	auto_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	auto_label.add_theme_font_size_override("font_size", 14)
	auto_label.add_theme_color_override("font_color", VoidTokens.GOLD_BRIGHT)
	auto_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	auto_badge.add_child(auto_label)
	for index: int in SLOT_COUNT:
		var tile := Tile.new()
		tile.name = "ClassSlot%d" % (index + 1)
		add_child(tile)
		tiles.append(tile)


## `class_resource` is {id, amount_x100, capacity_x100}; `class_slots` lists
## {skill_id, cost_x100, cooldown_remaining, cooldown_total, ready} in slot order.
## Safe to call every frame: unchanged inputs return at once. The starting state (no pool, no
## slots) is the hidden strip.
func show_state(class_resource: Dictionary, class_slots: Array) -> void:
	if class_resource == _seen_resource and class_slots == _seen_slots:
		return
	# Copies, so a caller that updates its dictionaries in place is still seen.
	_seen_resource = class_resource.duplicate(true)
	_seen_slots = class_slots.duplicate(true)
	var next := view(class_resource, class_slots)
	visible = next["visible"]
	if not visible:
		return
	name_label.text = next["name"]
	amount_label.text = "%d / %d" % [next["amount"], next["capacity"]]
	bar.max_value = maxi(1, next["capacity_x100"])
	bar.value = next["amount_x100"]
	_fill.bg_color = next["color"]
	for index: int in SLOT_COUNT:
		tiles[index].show_view(next["slots"][index])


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
		detail = "%ss" % CooldownModel.seconds_text(remaining)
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
