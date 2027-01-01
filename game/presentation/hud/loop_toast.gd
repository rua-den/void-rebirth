extends "res://game/presentation/hud/toast_strip.gd"
## The claim and milestone toast: the reward chip strip with a title and two coin slots. It lives
## above the menu, the combat HUD and the Bounty Board, ignores the pointer, and is placed by the
## shell outside the fight zone.

const Model = preload("res://game/presentation/hud/loop_toast_model.gd")

const SLOTS: PackedStringArray = ["title", "gold", "cogs"]
const WIDTHS: Dictionary = {"title": 310.0, "gold": 108.0, "cogs": 108.0}
## The toast owns its lifetime; the strip's own fade never starts (effects are reduced).
const _NO_FADE_SECONDS: float = 3600.0
const ICON_GAP: float = 5.0 # The chip row's separation.

var model := Model.new()
var _drawn: int = -1


func _init() -> void:
	super(SLOTS, WIDTHS)
	name = "LoopToast"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false


## True when the event is one this toast shows.
func push(event: Dictionary, now_msec: int) -> bool:
	if not model.push(event, now_msec):
		return false
	tick(now_msec)
	return true


func set_held(held: bool, now_msec: int) -> void:
	model.set_held(held)
	tick(now_msec)


func reset() -> void:
	model.clear()
	tick(0)


## Draws only when the toast changed.
func tick(now_msec: int) -> void:
	var shown := model.current(now_msec)
	if model.revision() == _drawn:
		return
	_drawn = model.revision()
	visible = not shown.is_empty()
	if shown.is_empty():
		clear()
		return
	var chips := {"title": {"icon_id": shown["icon_id"], "text": shown["title"], "tint": VoidTokens.INK}}
	if int(shown["gold"]) > 0:
		chips["gold"] = {"icon_id": "currency_gold", "text": "+%d" % int(shown["gold"]),
			"tint": VoidTokens.GOLD_BRIGHT}
	if int(shown["cogs"]) > 0:
		chips["cogs"] = {"icon_id": "currency_cogs", "text": "+%d" % int(shown["cogs"]), "tint": VoidTokens.INK}
	_widen_title(chips)
	show_chips(chips, shown["plain"], _NO_FADE_SECONDS)
	_fit_title()


## The title takes the room of every coin slot with nothing to show; the toast keeps its size.
func _widen_title(chips: Dictionary) -> void:
	var width := float(WIDTHS["title"])
	for slot: String in ["gold", "cogs"]:
		slot_node(slot).visible = chips.has(slot)
		if not chips.has(slot):
			width += float(WIDTHS[slot]) + SLOT_GAP
	slot_node("title").custom_minimum_size.x = width


## A title too long for its slot is set smaller rather than cut off: the toast cannot grow without
## reaching the combat status strip.
func _fit_title() -> void:
	var panel := slot_node("title")
	var icon := _slots["title"]["icon"] as Control
	var label := _slots["title"]["label"] as Label
	var room := panel.custom_minimum_size.x - panel.get_theme_stylebox(&"panel").get_minimum_size().x \
		- icon.custom_minimum_size.x - ICON_GAP
	var font := label.get_theme_font(&"font")
	var text := tr(label.text)
	var points := VoidTokens.FONT_SMALL + 4
	while points > VoidTokens.FONT_SMALL \
			and font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, points).x > room:
		points -= 1
	label.add_theme_font_size_override("font_size", points)


func plain_text() -> String:
	return tooltip_text if visible else ""
