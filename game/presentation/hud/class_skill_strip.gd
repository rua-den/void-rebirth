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
const ICON_RECT := Rect2(7.0, 30.0, 46.0, 46.0)
const BAR_WIDTH: float = 132.0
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
	var _cost_text: String
	var _cost_size: int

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
			_set_title(next["name"])
		if next["cost"] != view.get("cost", ""):
			_set_cost(next["cost"])
		view = next
		if tooltip_text != next["tip"]:
			tooltip_text = next["tip"]
		queue_redraw()

	func _notification(what: int) -> void:
		if what == NOTIFICATION_TRANSLATION_CHANGED and not view.is_empty():
			_set_title(view["name"])
			_set_cost(view["cost"])
			queue_redraw()

	func _set_cost(source: String) -> void:
		_cost_text = tr(source)
		_cost_size = _fit(get_theme_default_font(), _cost_text, 16, TILE_SIZE.x - ICON_RECT.end.x - 10.0)

	func _set_title(source: String) -> void:
		var font := get_theme_default_font()
		var title := tr(source)
		_title.clear()
		_title.add_string(title, font, _fit(font, title, 20, TILE_SIZE.x - 12.0, 16))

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

		if state == EMPTY:
			var prompt := tr("Skill Build")
			draw_string(font, Vector2(0.0, 54.0), tr("Empty"), HORIZONTAL_ALIGNMENT_CENTER, size.x, 20, VoidTokens.INK_MUTED)
			draw_string(font, Vector2(0.0, 77.0), prompt, HORIZONTAL_ALIGNMENT_CENTER, size.x,
				_fit(font, prompt, 16, size.x - 12.0), VoidTokens.GOLD)
			return

		var detail_x := 6.0
		if icon != null:
			draw_texture_rect(icon, ICON_RECT, false, Color.WHITE if state == READY else INACTIVE_ICON)
			detail_x = ICON_RECT.end.x + 4.0
		var room := size.x - detail_x - 6.0
		var detail := tr(view["detail"])
		var color := VoidTokens.INK_MUTED
		var wanted := 20
		if state == READY:
			color = VoidTokens.GOLD_BRIGHT
		elif state == NO_RESOURCE:
			detail = tr("Need")
			color = VoidTokens.DANGER
		elif state == COOLDOWN:
			# A high-contrast track below the artwork keeps the icon clear.
			var track := Rect2(8.0, size.y - 10.0, size.x - 16.0, 5.0)
			draw_rect(track, Style.TRACK_EMPTY)
			track.size.x *= view["fraction"]
			draw_rect(track, COOLDOWN_FILL)
		if not detail.is_empty():
			draw_string(font, Vector2(detail_x, 50.0), detail, HORIZONTAL_ALIGNMENT_CENTER, room,
				_fit(font, detail, wanted, room), color)
		if not _cost_text.is_empty():
			draw_string(font, Vector2(detail_x, 59.0 if state == COOLDOWN else 71.0),
				_cost_text, HORIZONTAL_ALIGNMENT_CENTER, room, _cost_size,
				VoidTokens.INK_MUTED if view["affordable"] else VoidTokens.DANGER)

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
var _empty_hint: VBoxContainer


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
	var auto_badge := PanelContainer.new()
	auto_badge.name = "AutoMode"
	auto_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	auto_badge.add_theme_stylebox_override("panel", Style.pill())
	column.add_child(auto_badge)
	name_label.add_theme_color_override("font_color", VoidTokens.GOLD_BRIGHT)
	auto_badge.add_child(name_label)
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
	# Show one full-width hint instead of repeating the same instruction twice.
	_empty_hint = VBoxContainer.new()
	_empty_hint.name = "EmptyClassSkills"
	_empty_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_empty_hint.alignment = BoxContainer.ALIGNMENT_CENTER
	_empty_hint.custom_minimum_size = Vector2(TILE_SIZE.x * SLOT_COUNT + 8.0, TILE_SIZE.y)
	add_child(_empty_hint)
	for text: String in ["Class Actives", "Menu › Skill Build"]:
		var label := Label.new()
		label.text = text
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.add_theme_font_size_override("font_size", 18)
		label.add_theme_color_override("font_color", VoidTokens.INK_MUTED if text == "Class Actives" else VoidTokens.GOLD)
		_empty_hint.add_child(label)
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
	var resource_changed := class_resource != _seen_resource
	var slots_changed := class_slots != _seen_slots
	if not resource_changed and not slots_changed:
		return
	visible = not class_resource.is_empty()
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
	var empty := class_slots.is_empty()
	_empty_hint.visible = empty
	for index: int in SLOT_COUNT:
		var tile := tiles[index]
		tile.visible = not empty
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
