extends Control
## Fixed-size toast slot. It never changes its own size or its neighbours' layout: reward chips sit in
## fixed slots and only fade in and out, and plain messages are one clipped line. `text_label`
## always carries the full plain text, even when the chips are what the player sees.

const Chips = preload("res://game/presentation/hud/toast_chips.gd")
const Registry = preload("res://game/presentation/ui/icons/ui_icon_registry.gd")
const GearIcon = preload("res://game/presentation/ui/inventory/gear_icon.gd")

const SLOT_WIDTH: Dictionary = {"exp": 124.0, "gold": 122.0, "cogs": 112.0, "item0": 46.0, "item1": 46.0, "more": 46.0, "warn": 168.0}
const SLOT_GAP: float = 5.0
const CHIP_HEIGHT: float = 34.0
## The footer plate behind the strip shows only for a plain text message; reward chips float.
const PLATE_ALPHA: float = 0.85
const FADE_SECONDS: float = 0.45
## The found-item card floats above the fixed strip, so the footer layout never moves.
const CARD_SIZE: Vector2 = Vector2(440.0, 92.0)
const CARD_LIFT: float = 14.0
const CARD_ICON: float = 68.0
## The steady "Pack full" note sits beside the card, above the strip.
const LOSS_POSITION: Vector2 = Vector2(452.0, -48.0)
## Room for the longest note.
const LOSS_EXTENT: Vector2 = Vector2(540.0, 48.0)

var text_label: Label
var _slot_names: PackedStringArray
var _widths: Dictionary
var _chips_root: HBoxContainer
var _slots: Dictionary = {}
var _fade: Tween
var _mode: StringName = &"empty"
var _card: PanelContainer
var _card_icon: TextureRect
var _card_name: Label
var _card_line: Label
var _card_edge: Color = Color.TRANSPARENT
var _loss: PanelContainer
var _loss_label: Label
var _loss_single: bool = false
var _card_warned: bool = false


static func slot_total_width() -> float:
	var total := SLOT_GAP * float(Chips.SLOTS.size() - 1)
	for slot: String in Chips.SLOTS:
		total += float(SLOT_WIDTH[slot])
	return total


## Where the card and the note float, relative to the strip. Arena click targets stay out.
static func floating_rects() -> Array[Rect2]:
	return [Rect2(Vector2(0.0, -(CARD_SIZE.y + CARD_LIFT)), CARD_SIZE), Rect2(LOSS_POSITION, LOSS_EXTENT)]


## The reward slots by default; another strip (the loop toast) passes its own slots and widths.
func _init(slot_names: PackedStringArray = Chips.SLOTS, widths: Dictionary = SLOT_WIDTH) -> void:
	_slot_names = slot_names
	_widths = widths
	var total := SLOT_GAP * float(slot_names.size() - 1)
	for slot: String in slot_names:
		total += float(widths[slot])
	custom_minimum_size = Vector2(total, CHIP_HEIGHT)
	size = custom_minimum_size
	mouse_filter = Control.MOUSE_FILTER_PASS
	size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_chips_root = HBoxContainer.new()
	_chips_root.name = "ToastChips"
	_chips_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_chips_root.add_theme_constant_override("separation", int(SLOT_GAP))
	_chips_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_chips_root)
	for slot: String in _slot_names:
		_chips_root.add_child(_make_slot(slot))
	text_label = Label.new()
	text_label.name = "ToastText"
	text_label.theme_type_variation = &"ValueLabel"
	text_label.add_theme_font_size_override("font_size", VoidTokens.FONT_SMALL + 1)
	text_label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	text_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	text_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	text_label.clip_text = true
	text_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	text_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(text_label)
	_chips_root.modulate.a = 0.0
	_make_card()
	_make_loss_note()


## `single` is the first loss: while its card is on screen the note would only repeat it.
func set_pack_loss(text: String, single: bool) -> void:
	_loss_single = single
	if _loss_label.text != text:
		_loss_label.text = text
	_place_loss_note()


func _process(_delta: float) -> void:
	_place_loss_note()


func _place_loss_note() -> void:
	var carded := _card.visible and _card_warned and _card.modulate.a > 0.05
	_loss.visible = not _loss_label.text.is_empty() and not (_loss_single and carded)


func _make_loss_note() -> void:
	_loss = PanelContainer.new()
	_loss.name = "PackLoss"
	_loss.theme_type_variation = &"ChipDanger"
	_loss.position = LOSS_POSITION
	_loss.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_loss.visible = false
	add_child(_loss)
	_loss_label = Label.new()
	_loss_label.theme_type_variation = &"ChipLabel"
	_loss_label.add_theme_font_size_override("font_size", VoidTokens.FONT_SMALL + 4)
	_loss_label.add_theme_color_override("font_color", VoidTokens.DANGER)
	_loss_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_loss.add_child(_loss_label)


func _enter_tree() -> void:
	if _mode == &"empty":
		_set_plate(0.0)


func _plate() -> CanvasItem:
	return get_parent() as CanvasItem


func _set_plate(alpha: float) -> void:
	var plate := _plate()
	if plate != null and not is_equal_approx(plate.self_modulate.a, alpha):
		plate.self_modulate.a = alpha


func mode() -> StringName:
	return _mode


func slot_node(slot: String) -> Control:
	return _slots[slot]["panel"] if _slots.has(slot) else null


func slot_text(slot: String) -> String:
	return (_slots[slot]["label"] as Label).text if _slots.has(slot) else ""


func slot_shown(slot: String) -> bool:
	return _slots.has(slot) and (_slots[slot]["panel"] as Control).modulate.a > 0.5


## Reward chips. `plain` is the full text for the tooltip and the accessibility label.
func show_chips(chips: Dictionary, plain: String, hold_seconds: float) -> void:
	_mode = &"chips" if not chips.is_empty() else &"empty"
	_set_plate(0.0)  # chips float on their own plates
	text_label.visible = false
	tooltip_text = plain
	_show_card(chips.get("card", {}))
	for slot: String in _slot_names:
		var entry: Dictionary = _slots[slot]
		var panel: Control = entry["panel"]
		if not chips.has(slot):
			panel.modulate.a = 0.0
			continue
		var chip: Dictionary = chips[slot]
		var icon_id := String(chip.get("icon_id", ""))
		var icon: TextureRect = entry["icon"]
		icon.texture = Registry.texture(icon_id) if not icon_id.is_empty() else null
		if chip.get("texture") is Texture2D:
			icon.texture = chip["texture"]
		# Exact item art is larger than a glyph so it stays readable.
		var extent := 28.0 if chip.has("texture") else 22.0
		icon.custom_minimum_size = Vector2(extent, extent)
		if chip.has("frame"):
			panel.add_theme_stylebox_override(&"panel", _framed(chip["frame"]))
		else:
			panel.remove_theme_stylebox_override(&"panel")
		icon.visible = icon.texture != null
		var label: Label = entry["label"]
		if label.text != String(chip.get("text", "")):
			label.text = String(chip.get("text", ""))
		label.visible = not label.text.is_empty()
		label.add_theme_color_override("font_color", chip.get("tint", VoidTokens.INK))
		panel.modulate.a = 1.0
	_restart_fade(hold_seconds)


## Quality frame with slim content margins: the shared nine-patch would otherwise
## pad past the fixed chip height and clip the whole strip.
static func _framed(edge: Color) -> StyleBox:
	var box := GearIcon.frame_box(VoidTokens.PANEL_RAISED, edge, 8, 2).duplicate() as StyleBox
	box.set_content_margin_all(3.0)
	return box


## One clipped line of plain text for ordinary messages. Empty text hides the toast.
func show_text(text: String, tooltip: String = "") -> void:
	_stop_fade()
	_chips_root.modulate.a = 0.0
	_card.visible = false
	_set_plate(PLATE_ALPHA if not text.is_empty() else 0.0)
	text_label.visible = not text.is_empty()
	if text_label.text != text:
		text_label.text = text
	tooltip_text = tooltip if not tooltip.is_empty() else text
	_mode = &"text" if not text.is_empty() else &"empty"


func clear() -> void:
	show_text("")
	for slot: String in _slot_names:
		(_slots[slot]["panel"] as Control).modulate.a = 0.0


func _make_slot(slot: String) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.name = "Slot_" + slot
	panel.theme_type_variation = &"Chip"
	panel.custom_minimum_size = Vector2(float(_widths[slot]), CHIP_HEIGHT)
	panel.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.clip_contents = true
	panel.modulate.a = 0.0
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 5)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(row)
	var icon := TextureRect.new()
	icon.custom_minimum_size = Vector2(22.0, 22.0)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(icon)
	var label := Label.new()
	label.theme_type_variation = &"ChipLabel"
	label.add_theme_font_size_override("font_size", VoidTokens.FONT_SMALL + 4)
	label.autowrap_mode = TextServer.AUTOWRAP_OFF
	label.clip_text = true
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(label)
	_slots[slot] = {"panel": panel, "icon": icon, "label": label}
	return panel


func _make_card() -> void:
	_card = PanelContainer.new()
	_card.name = "ItemCard"
	_card.position = Vector2(0.0, -(CARD_SIZE.y + CARD_LIFT))
	_card.size = CARD_SIZE
	_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_card.visible = false
	add_child(_card)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_card.add_child(row)
	_card_icon = TextureRect.new()
	_card_icon.custom_minimum_size = Vector2(CARD_ICON, CARD_ICON)
	_card_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_card_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_card_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_card_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(_card_icon)
	var text := VBoxContainer.new()
	text.alignment = BoxContainer.ALIGNMENT_CENTER
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(text)
	_card_name = _card_label(text, 30)
	_card_line = _card_label(text, 23)


func _card_label(parent: Control, font_size: int) -> Label:
	var label := Label.new()
	label.add_theme_font_size_override("font_size", font_size)
	label.clip_text = true
	label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(label)
	return label


func _show_card(card: Dictionary) -> void:
	_card.visible = not card.is_empty()
	_card_warned = bool(card.get("warned", false))
	if card.is_empty():
		return
	_card_icon.texture = card["texture"]
	_card_name.text = card["name"]
	_card_name.add_theme_color_override("font_color", card["tint"])
	_card_line.text = card["line"]
	_card_line.add_theme_color_override("font_color", card["line_tint"])
	if _card_edge != card["tint"]:
		_card_edge = card["tint"]
		var box := GearIcon.frame_box(VoidTokens.PANEL_RAISED, _card_edge, 10, 3).duplicate() as StyleBox
		box.set_content_margin_all(10.0)
		_card.add_theme_stylebox_override(&"panel", box)


func _restart_fade(hold_seconds: float) -> void:
	_stop_fade()
	_chips_root.modulate.a = 1.0
	_card.modulate.a = 1.0
	if not is_inside_tree():
		return
	_fade = create_tween()
	_fade.tween_interval(maxf(0.0, hold_seconds))
	_fade.tween_property(_chips_root, "modulate:a", 0.0, FADE_SECONDS)
	_fade.parallel().tween_property(_card, "modulate:a", 0.0, FADE_SECONDS)


func _stop_fade() -> void:
	if _fade != null and _fade.is_valid():
		_fade.kill()
	_fade = null
