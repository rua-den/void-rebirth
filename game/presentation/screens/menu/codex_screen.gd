extends ColorRect
## Read only the discovered pages in the selected character's projection.
signal dismissed

const Widgets = preload("res://game/presentation/ui/shared/ui_widgets.gd")
const ItemNames = preload("res://game/presentation/ui/shared/item_names.gd")
const TABS := {"area": "Areas", "enemy": "Enemies", "gear": "Gear", "title": "Titles", "filter": "Auto-salvage"}
const RULES := "Automatically salvage new Bronze combat drops only after you discover the item type. " \
	+ "A drop must score lower than your equipped item in the same slot. Weapons must match its family.\n\n" \
	+ "You keep ties, drops for empty slots, unknown comparisons, locked items, Silver and Gold, " \
	+ "first guaranteed drops, unique rewards and purchases. Your Pack, Stash and equipped gear stay untouched."

var _book: Dictionary
var _submit: Callable
var _kind := "area"
var _source: Dictionary = {}
var _tabs: Dictionary
var _pages: Array[Dictionary] = []
var _index := ItemList.new()
var _title := Label.new()
var _summary := Label.new()
var _details := Label.new()
var _scroll := ScrollContainer.new()
var _action: Button
var _status := Label.new()
var _back: Button
var _selected: Dictionary


func setup(book: Dictionary, widgets: Widgets, submit: Callable, template := "") -> void:
	name = "Codex"
	color = Color("080d19f5")
	z_index = 460
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_read_book(book)
	_submit = submit
	var panel := widgets._panel()
	add_child(panel)
	panel.set_anchor_and_offset(SIDE_RIGHT, 0.9, 0)
	panel.set_anchor_and_offset(SIDE_BOTTOM, 0.9, 0)
	panel.set_anchor_and_offset(SIDE_LEFT, 0.1, 0)
	panel.set_anchor_and_offset(SIDE_TOP, 0.1, 0)
	var head := HBoxContainer.new()
	panel.add_child(head)
	var label := widgets.styled_label("CODEX", &"HeadingLabel")
	head.add_theme_constant_override("separation", 18)
	head.add_child(label)
	_summary.size_flags_horizontal = SIZE_EXPAND_FILL
	_summary.theme_type_variation = &"MutedLabel"
	_summary.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	head.add_child(_summary)
	head.add_child(widgets.chip("Equipped score  %d" % book.score, &"ChipGold"))
	_back = widgets._button("BACK TO PACK" if template != "" else "BACK", _close)
	_back.name = "CloseCodex"
	head.add_child(_back)
	var tabs := HBoxContainer.new()
	panel.add_child(tabs)
	for key: String in TABS:
		var tab := widgets._button(TABS[key], _show_kind.bind(key))
		tab.name = "Codex_" + key
		tab.toggle_mode = true
		tab.size_flags_horizontal = SIZE_EXPAND_FILL
		tabs.add_child(tab)
		_tabs[key] = tab
	var body := HBoxContainer.new()
	body.size_flags_vertical = SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 24)
	panel.add_child(body)
	_index.name = "CodexIndex"
	_index.custom_minimum_size.x = 315
	_index.add_theme_font_size_override("font_size", 19)
	_index.add_theme_constant_override("v_separation", 12)
	_index.add_theme_stylebox_override("panel", widgets._stylebox(Color("141d29"), 8))
	for state: String in ["selected", "selected_focus"]:
		_index.add_theme_stylebox_override(state, widgets._stylebox(Color("34465e"), 6))
	_index.item_selected.connect(_select)
	body.add_child(_index)
	var column := VBoxContainer.new()
	column.size_flags_horizontal = SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation", 12)
	body.add_child(column)
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.size_flags_vertical = SIZE_EXPAND_FILL
	_scroll.focus_mode = FOCUS_ALL
	_scroll.gui_input.connect(_scroll_input)
	column.add_child(_scroll)
	var content := VBoxContainer.new()
	content.size_flags_horizontal = SIZE_EXPAND_FILL
	content.add_theme_constant_override("separation", 16)
	_scroll.add_child(content)
	_title.name = "CodexPageTitle"
	_title.theme_type_variation = &"HeadingLabel"
	_title.add_theme_color_override("font_color", VoidTokens.GOLD_BRIGHT)
	_details.name = "CodexDetails"
	_details.theme_type_variation = &"BodyLabel"
	for text: Label in [_title, _details]:
		text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		content.add_child(text)
	_status.theme_type_variation = &"MutedLabel"
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(_status)
	_action = widgets._button("", _apply)
	_action.name = "CodexAction"
	column.add_child(_action)
	if template != "":
		for page: Dictionary in _book.pages:
			if page.kind == "gear" and page.id == template:
				_source = page
				break
		var area := String(_source.get("area_id", ""))
		if not area.is_empty():
			for page: Dictionary in _book.pages:
				if page.kind == "area" and page.id == area:
					_show_kind("area", area)
					_back.grab_focus()
					return
		_show_kind("gear", template)
	else:
		_show_kind("area")
	_back.grab_focus()


func _read_book(book: Dictionary) -> void:
	_book = book.duplicate(true)
	var names := {}
	for page: Dictionary in _book.pages:
		if page.kind == "gear" and page.name == String(page.id).capitalize():
			names[page.name] = ItemNames.of(page.id)
			page.name = names[page.name]
	for page: Dictionary in _book.pages:
		if page.kind == "area":
			for key: String in names:
				page.detail = String(page.detail).replace(key, names[key])


func _show_kind(kind: String, id := "") -> void:
	_kind = kind
	for key: String in _tabs:
		_tabs[key].set_pressed_no_signal(key == kind)
	_index.clear()
	_pages.clear()
	var active := 0
	var pin := "None"
	var title := "None"
	for page: Dictionary in _book.pages:
		if page.id == _book.pin:
			pin = page.name
		if page.kind == "title" and page.id == _book.title:
			title = page.name
		if page.kind != kind:
			continue
		if page.id == id:
			active = _pages.size()
		_index.add_item(page.name)
		_pages.append(page)
	_summary.text = "Pinned · %s     Title · %s" % [pin, title]
	_summary.tooltip_text = _summary.text
	_index.visible = not _pages.is_empty()
	if not id.is_empty() and (_pages.is_empty() or _pages[active].id != id):
		_index.hide()
		_select(-1)
		return
	if _index.visible:
		_index.select(active)
		_index.ensure_current_is_visible.call_deferred()
	_select(active)


func _select(index: int) -> void:
	_selected = _pages[index] if index >= 0 and index < _pages.size() else {}
	_scroll.scroll_vertical = 0
	_status.text = ""
	_action.hide()
	if _kind == "filter":
		_title.text = "Auto-salvage · " + ("On" if _book.filter else "Off")
		_details.text = RULES + "\n\n" + String(_book.get("preview", ""))
		_action.text = "DISABLE FOR THIS CHARACTER" if _book.filter else "ENABLE FOR THIS CHARACTER"
		_action.show()
	elif _selected.is_empty():
		_title.text = TABS[_kind]
		_details.text = "No known source for this item." if index < 0 else "Nothing discovered yet."
	else:
		_title.text = _selected.name
		_details.text = _selected.detail
		if _kind == "area" and _source.get("area_id", "") == _selected.id:
			_details.text = "%s\n%s\n\n%s" % [_source.name, _source.detail, _details.text]
		if _kind == "title":
			_action.text = "CLEAR TITLE" if _book.title == _selected.id else "WEAR TITLE"
			_action.show()
		elif _selected.pinnable:
			_action.text = "UNPIN" if _book.pin == _selected.id else "PIN AS NEXT GOAL"
			_action.show()


func _apply() -> void:
	if not _action.visible or not is_inside_tree():
		return
	var op := &"title" if _kind == "title" else (&"filter" if _kind == "filter" else &"pin")
	var value := "off" if _book.filter else "on"
	if op != &"filter":
		value = "" if _book[op] == _selected.id else _selected.id
	var updated: Dictionary = _submit.call(op, value)
	if updated.is_empty():
		_status.text = "Could not save. Close and reopen the Codex to retry."
		return
	_read_book(updated)
	_show_kind(_kind, _selected.get("id", ""))
	_status.text = "Saved for this character."
	if _action.visible:
		_action.grab_focus()


func _scroll_input(event: InputEvent) -> void:
	for key: String in ["ui_up", "ui_down", "ui_page_up", "ui_page_down"]:
		if event.is_action_pressed(key, true):
			var distance := int(_scroll.size.y) if key.contains("page") else 36
			_scroll.scroll_vertical += distance if key.ends_with("down") else -distance
			_scroll.accept_event()
			return


func _input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_close()


func _close() -> void:
	dismissed.emit()
	queue_free()
