extends "res://game/presentation/hud/toast_strip.gd"
## The claim and milestone toast: the reward chip strip with a title and two coin slots. It lives
## above the menu, the combat HUD and the Bounty Board, ignores the pointer, and is placed by the
## shell outside the fight zone.

const Model = preload("res://game/presentation/hud/loop_toast_model.gd")

const SLOTS: PackedStringArray = ["title", "gold", "cogs"]
const WIDTHS: Dictionary = {"title": 310.0, "gold": 108.0, "cogs": 108.0}
## The toast owns its lifetime; the strip's own fade never starts (effects are reduced).
const _NO_FADE_SECONDS: float = 3600.0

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
	_widen_title(shown["wide"])
	show_chips(chips, shown["plain"], _NO_FADE_SECONDS)


## The title takes the coin slots' room when there are no coins to show; the toast keeps its size.
func _widen_title(wide: bool) -> void:
	slot_node("gold").visible = not wide
	slot_node("cogs").visible = not wide
	slot_node("title").custom_minimum_size.x = custom_minimum_size.x if wide else float(WIDTHS["title"])


func plain_text() -> String:
	return tooltip_text if visible else ""
