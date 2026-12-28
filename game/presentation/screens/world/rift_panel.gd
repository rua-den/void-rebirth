extends VBoxContainer
## The world rail scrolls the preview and its commands together.
const Widgets = preload("res://game/presentation/ui/shared/ui_widgets.gd")
var _options: Array
var _choice := 0
var _detail: Label
var _floor: Button


func setup(model: Dictionary, widgets: Widgets, actions: Dictionary) -> void:
	name = "RiftPanel"
	var rift: Dictionary = model.rift
	add_theme_constant_override("separation", 10)
	widgets.section_header(self, "VOID RIFT    ·    BEST %d" % rift.best_floor)
	_detail = widgets._wrapped_label("", 15, VoidTokens.INK, 0)
	add_child(_detail)
	if rift.pending:
		_detail.text = "Make room in your Pack and collect your Tier III Silver to enter again."
		var claim := widgets._button("CLAIM SILVER", actions.claim_rift)
		claim.name = "ClaimRift"
		Widgets.set_disabled(claim, not rift.has_room)
		add_child(claim)
		return
	_options = rift.options
	if _options.is_empty():
		_detail.text = "No further runs available."
		return
	var bar := HBoxContainer.new()
	bar.add_theme_constant_override("separation", 10)
	add_child(bar)
	_floor = widgets._button("", _cycle)
	_floor.name = "RiftFloor"
	_floor.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_floor.tooltip_text = "Choose the next unlocked starting floor."
	Widgets.set_disabled(_floor, _options.size() == 1)
	bar.add_child(_floor)
	var start: Callable = actions.start_rift
	var enter := widgets._button("ENTER RIFT", func() -> void: start.call(_options[_choice].floor))
	enter.name = "StartRift"
	enter.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	Widgets.set_disabled(enter, not model.get("can_start", false))
	bar.add_child(enter)
	_select(_options.size() - 1)


func _cycle() -> void:
	_select((_choice + 1) % _options.size())


func _select(index: int) -> void:
	_choice = index
	var option: Dictionary = _options[index]
	_floor.text = "FLOOR %d%s" % [option.floor, "   ›" if _options.size() > 1 else ""]
	_detail.text = "Threshold wave  ·  %d cogs\n%s\nFloor %d  ·  %s  ·  Tier III Silver" % [
		option.cogs, option.modifiers if not option.modifiers.is_empty() else "No modifiers",
		option.floor + 9, option.next_boss]
