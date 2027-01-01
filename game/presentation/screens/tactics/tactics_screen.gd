extends CanvasLayer
## Detached menu draft. Only Apply crosses the character checkpoint.
const Rules = preload("res://game/controllers/idle/tactics_rules.gd")
const Evaluator = preload("res://game/controllers/idle/tactics_evaluator.gd")
const Widgets = preload("res://game/presentation/ui/shared/ui_widgets.gd")
const Glyphs = preload("res://game/presentation/ui/icons/skill_glyphs.gd")
const Skills = preload("res://game/presentation/screens/skill_build/skill_build_model.gd")
const Strip = preload("res://game/presentation/hud/class_skill_strip.gd")
const Theme_ = preload("res://assets/ui/theme/void_theme.tres")

var _widgets: Widgets
var _draft: Dictionary
var _initial: Dictionary
var _profession: String
var _slots := {}
## Class slots on screen: two at least, more when the rank or the saved build has them.
var _class_count := 2
## Class slots the rank has opened; a slot past these is locked, not merely empty.
var _open_count := 0
var _counts: Dictionary
var _apply: Callable
var _panel: VBoxContainer
var _notice: Label
var _editing := -1
var _confirm := false


func setup(model: Dictionary, widgets: Widgets, apply: Callable) -> void:
	name = "TacticsLayer"
	layer = 90
	_widgets = widgets
	_apply = apply
	var info: Dictionary = model.tactics
	_profession = info.profession
	_initial = info.draft
	_counts = info.counts
	_draft = _initial.duplicate(true)
	_slots.weapon = String(model.get("weapon_family", ""))
	for i in info.slots.size():
		_slots[Rules.CLASS_SLOTS[i]] = String(info.slots[i])
	_open_count = RankRules.class_slots(StringName(model.get("rank_id", "")))
	_class_count = clampi(maxi(_open_count, info.slots.size()), 2, Rules.CLASS_SLOTS.size())
	var shade := ColorRect.new()
	shade.color = Color("090d19f5")
	shade.theme = Theme_
	add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	shade.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_panel = _widgets._panel()
	_panel.custom_minimum_size.x = 1570
	center.add_child(_panel)
	_refresh()


func _unhandled_key_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		if _confirm or _editing >= 0:
			_confirm = false
			_edit(-1)
		else:
			queue_free()


func _line() -> HBoxContainer:
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 14)
	_panel.add_child(line)
	return line


func _label(line: HBoxContainer, text: String, style: StringName = &"BodyLabel") -> Label:
	var label := _widgets.styled_label(text, style)
	line.add_child(label)
	return label


func _button(line: HBoxContainer, text: String, action: Callable, primary := false) -> Button:
	var button := _widgets._button(text, action, primary)
	line.add_child(button)
	return button


func _refresh() -> void:
	for child in _panel.get_children():
		_panel.remove_child(child)
		child.queue_free()
	var top := _line()
	_label(top, "TACTICS   /   " + _profession.to_upper(), &"HeadingLabel")
	_label(top, "Character rules   ·   Saved on Apply", &"MutedLabel").size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var toggle := _button(top, "AUTO ON" if _draft.auto else "AUTO OFF", _toggle_auto, _draft.auto)
	toggle.grab_focus()
	for preset: String in Rules.PRESETS:
		_button(top, preset.capitalize(), _preset.bind(preset), _draft.preference == preset)
	var slots := _line()
	for slot: String in ["weapon"] + Rules.CLASS_SLOTS.slice(0, _class_count):
		var id: String = _slots.get(slot, "")
		var caption := "Inactive · Empty slot" if id == "" else id.capitalize()
		if id == "" and slot != "weapon" and Rules.CLASS_SLOTS.find(slot) < _open_count:
			slots.add_child(_empty_slot())
		else:
			var icon := _widgets.icon_rect("lock" if id == "" or slot != "weapon" else "weapon_" + id, 40.0)
			slots.add_child(icon)
			if id != "" and slot != "weapon":
				icon.texture = Glyphs.texture(StringName(id))
				caption = Skills.skill_name(StringName(id))
		# With three or four class slots one line each is too narrow: name under slot.
		var label := _label(slots, slot.capitalize() + ("   /   " if _class_count == 2 else "\n") + caption)
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if _class_count > 2:
			label.clip_text = true
			label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			label.tooltip_text = caption
	_panel.add_child(HSeparator.new())
	if _editing < 0:
		_label(_line(), "Priority runs from top to bottom. All conditions in a row must match. Use separate rows for OR.", &"MutedLabel")
		for i in 6:
			_row(i)
	else:
		_editor()
		return
	_panel.add_child(HSeparator.new())
	var trial := _line()
	_button(trial, "Test", _test)
	_notice = _label(trial, "Sample   ·   25% HP, 60 resource, boss and two guards within 100. Equipped slots ready.")
	var footer := _line()
	if _confirm:
		_label(footer, "Replace unsaved rules?").size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_button(footer, "Keep editing", _edit.bind(-1))
		_button(footer, "Replace rules", _reset, true)
	else:
		_button(footer, "Reset to class default", _reset)
		_label(footer, " ").size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_button(footer, "Cancel", queue_free)
		_button(footer, "Apply and save", _commit, true)


## The HUD's empty class slot (a "+" square), at the size of the icons beside it.
func _empty_slot() -> Control:
	var tile := Strip.Tile.new()
	tile.name = "EmptyClassSlot"
	tile.view = {"state": Strip.EMPTY}
	tile.custom_minimum_size = Vector2(40.0, 40.0)
	tile.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return tile


func _row(i: int) -> void:
	var line := _line()
	_label(line, "%02d" % (i + 1), &"HeadingLabel")
	var rows: Array = _draft.custom_rules
	if i >= rows.size():
		_button(line, "+ Add rule", _add.bind({})).disabled = i > rows.size()
		return
	var rule: Dictionary = rows[i]
	_button(line, "On" if rule.enabled else "Off", _toggle.bind(rule), rule.enabled).custom_minimum_size.x = 94
	var parts := PackedStringArray()
	for c: Dictionary in rule.when:
		parts.append(_caption(c))
	var summary := "  AND  ".join(parts) + "    →    " + _caption(rule.then)
	var edit := _button(line, summary, _edit.bind(i))
	edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	edit.alignment = HORIZONTAL_ALIGNMENT_LEFT
	edit.clip_text = true
	edit.tooltip_text = summary
	var hint := "%d× last run" % int(_counts.get(rule.id, 0)) if _initial.custom_rules.has(rule) else "New rule"
	for clause: Dictionary in rule.when + [rule.then]:
		if clause.has("slot") and _slots.get(clause.slot, "") == "":
			hint = "Empty " + clause.slot.capitalize()
	_label(line, hint, &"MutedLabel").custom_minimum_size.x = 190
	_button(line, "↑", _move.bind(i, -1)).disabled = i == 0
	_button(line, "↓", _move.bind(i, 1)).disabled = i == rows.size() - 1
	_button(line, "Copy", _add.bind(rule)).disabled = rows.size() == 6
	_button(line, "Remove", _remove.bind(rows, i)).name = "Remove"


func _caption(c: Dictionary) -> String:
	var fields: Array = Rules.CONDITIONS.get(c.type, Rules.ACTIONS.get(c.type))
	if c.type == "enemies_within":
		return "%d+ enemies within %d" % [c.count, c.radius]
	return String(c.type).capitalize().replace("Hp", "HP") + " " + str(c[fields[0]]).capitalize() \
		+ ("%" if c.has("pct") else "")


func _editor() -> void:
	var rule: Dictionary = _draft.custom_rules[_editing]
	_label(_line(), "EDIT RULE   %02d" % (_editing + 1), &"HeadingLabel")
	for i in rule.when.size():
		var line := _line()
		_label(line, "IF" if i == 0 else "AND").custom_minimum_size.x = 100
		_clause(line, rule.when[i], Rules.CONDITIONS)
		_button(line, "Remove", _remove.bind(rule.when, i)).disabled = rule.when.size() == 1
	_button(_line(), "+ Condition", _extra.bind(rule)).disabled = rule.when.size() >= 3
	var then := _line()
	_label(then, "THEN").custom_minimum_size.x = 100
	_clause(then, rule.then, Rules.ACTIONS)
	_button(_line(), "Done", _edit.bind(-1), true)


func _picker(line: HBoxContainer, options: Array, selected: String, change: Callable) -> void:
	var picker := OptionButton.new()
	picker.custom_minimum_size = Vector2(320, 54)
	picker.add_theme_font_size_override("font_size", 24)
	line.add_child(picker)
	for option: String in options:
		picker.add_item(option.capitalize().replace("Hp", "HP"))
		var locked_slot := Rules.CLASS_SLOTS.find(option) >= _class_count
		if locked_slot or (_profession == "base" and option == "resource_at_least"):
			picker.set_item_disabled(picker.item_count - 1, true)
	picker.select(options.find(selected))
	picker.item_selected.connect(func(i: int) -> void: change.call(String(options[i])))


func _clause(line: HBoxContainer, c: Dictionary, schema: Dictionary) -> void:
	_picker(line, schema.keys(), c.type, func(kind: String) -> void:
		c.clear()
		c.merge(Rules.clause(kind))
		_refresh())
	for field: String in schema[c.type]:
		if Rules.OPTIONS.has(field):
			_picker(line, Rules.OPTIONS[field], c[field], func(value: String) -> void: c[field] = value)
		else:
			_label(line, field.capitalize())
			var stepper := SpinBox.new()
			var bounds: Array = Rules.LIMITS[field]
			stepper.min_value = bounds[0]
			stepper.max_value = bounds[1]
			stepper.step = bounds[2]
			stepper.value = c[field]
			stepper.custom_minimum_size.x = 140
			line.add_child(stepper)
			stepper.value_changed.connect(func(value: float) -> void: c[field] = int(value))


func _extra(rule: Dictionary) -> void:
	rule.when.append(Rules.clause("target_is", "any"))
	_refresh()


func _toggle_auto() -> void:
	_draft.auto = not _draft.auto
	_refresh()


func _preset(value: String) -> void:
	_draft.preference = value
	_refresh()


func _edit(i: int) -> void:
	_confirm = false
	_editing = i
	_refresh()


func _toggle(rule: Dictionary) -> void:
	rule.enabled = not rule.enabled
	_refresh()


func _move(i: int, delta: int) -> void:
	var rows: Array = _draft.custom_rules
	rows.insert(i + delta, rows.pop_at(i))
	_refresh()


func _add(source: Dictionary) -> void:
	var rows: Array = _draft.custom_rules
	var rule := source.duplicate(true)
	if rule.is_empty():
		rule = {"enabled": true, "when": [Rules.clause("target_is", "any")], "then": Rules.clause("cast", "weapon")}
	for id: String in Rules.IDS:
		if rows.all(func(r: Dictionary) -> bool: return r.id != id):
			rule.id = id
			rows.append(rule)
			_edit(rows.size() - 1 if source.is_empty() else -1)
			return


func _remove(rows: Array, i: int) -> void:
	rows.remove_at(i)
	_refresh()


func _reset() -> void:
	if not _confirm and _draft != _initial:
		_confirm = true
	else:
		_draft.custom_rules = Rules.defaults(_profession)
		_confirm = false
	_refresh()


func _test() -> void:
	var blocks := {}
	for slot: String in _slots:
		if _slots[slot] != "":
			blocks[slot] = ""
	var foes := []
	for i in 3:
		foes.append({"id": i + 1, "distance": 40 + 20 * i, "eligible": true, "hp": 90 - 40 * i,
			"max_hp": 100, "boss": i == 0, "elite": i == 1, "ranged": i == 2, "blocks": blocks})
	var result := Evaluator.evaluate(_draft, {"current": 1, "foes": foes, "hp": 25, "max_hp": 100,
		"resource": 6000, "reach": 100, "statuses": {}})
	_notice.text = "First %s   ·   Target %s   ·   Blocked %s   ·   %s %s" % [
		result.get("first") if result.first else "—", ["—", "Boss", "Elite", "Ranged"][result.target],
		result.blocked if result.blocked else "—", "Fallback" if result.fallback else "Cast",
		result.cast if result.cast else "—"]


func _commit() -> void:
	if Rules.valid(_draft, _profession != "base") and _apply.call(_draft):
		queue_free()
	else:
		_notice.text = "Could not apply. Reopen Tactics to refresh the character."
