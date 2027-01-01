extends Control
## Bounty Board and Milestones overlay, opened from the menu. It renders the facade's read model
## and sends the facade's scoped commands; rewards, progress and eligibility are never computed here.

const Widgets = preload("res://game/presentation/ui/shared/ui_widgets.gd")
const Pack = preload("res://game/presentation/screens/inventory/pack_popup.gd")
const ItemNames = preload("res://game/presentation/ui/shared/item_names.gd")
const GearIcon = preload("res://game/presentation/ui/inventory/gear_icon.gd")
const Wearables = preload("res://game/presentation/characters/gear/v101_w2_wearable_visuals.gd")
const Theme_ = preload("res://assets/ui/theme/void_theme.tres")
const LAYER_NAME: String = "BountyLayer"

var _widgets: Widgets
var _game: MvpGame
var _opener: Control
var _tab: StringName = &"bounties"
var _body: VBoxContainer
var _wallet: Label
var _status: Label
var _tabs: Dictionary = {}
var _shown: Array = []
var _notice: String = ""
var _confirm_revision := -1
var _sending: bool = false


## The menu entry. No button at all when the route has no bounties.
static func add_entry(column: Control, widgets: Widgets, model: Dictionary, profile_ready: bool,
		actions: Dictionary) -> void:
	if not actions.has("open_bounties") or not model.has("loop_goals"):
		return
	var goals: Dictionary = model["loop_goals"]
	var waiting := int(goals["unopened_chests"])
	var caption := "BOUNTIES"
	if not (goals["claimable_bounty"] as Dictionary).is_empty():
		caption += "  ·  CLAIM"
	elif waiting > 0:
		caption += "  ·  %d CHEST%s" % [waiting, "" if waiting == 1 else "S"]
	var open_panel: Callable = actions["open_bounties"]
	var button := widgets._button(caption, func() -> void:
		open_panel.call(column.get_node("OpenBounties")))
	button.name = "OpenBounties"
	button.icon = Widgets.icon("chest")
	button.add_theme_constant_override("icon_max_width", 26)
	button.tooltip_text = "Bounty Board, Milestones and Void Merchant"
	Widgets.set_disabled(button, not profile_ready)
	column.add_child(button)


static func open(opener: Control, game: MvpGame, widgets: Widgets) -> CanvasLayer:
	var viewport := opener.get_viewport()
	var existing := viewport.get_node_or_null(LAYER_NAME)
	if existing != null:
		return existing as CanvasLayer
	var layer := CanvasLayer.new()
	layer.name = LAYER_NAME
	layer.layer = 40
	var screen: Control = load("res://game/presentation/screens/bounty/bounty_screen.gd").new()
	screen.name = "BountyScreen"
	screen._opener = opener
	screen._game = game
	screen._widgets = widgets
	layer.add_child(screen)
	viewport.add_child(layer)
	return layer


func _ready() -> void:
	theme = Theme_
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_build()
	_game.state_changed.connect(_on_state_changed)
	get_viewport().gui_focus_changed.connect(_on_focus_changed)
	# Every open sends the free draw: a first board, or the redraw of cards a freshly promoted
	# character can never finish (V101-D59). A draw that changes nothing writes nothing.
	var model := _game.get_read_model()
	_game.bounty_command(&"draw", "", StringName(model.get("selected_character_id", "")),
		int(model.get("profile_revision", -1)))
	_render(_game.get_read_model())
	_focus_default.call_deferred()


func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.is_pressed() and not event.is_echo() \
			and (event as InputEventKey).keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		close()


func close() -> void:
	if get_viewport().gui_focus_changed.is_connected(_on_focus_changed):
		get_viewport().gui_focus_changed.disconnect(_on_focus_changed)
	if _game.state_changed.is_connected(_on_state_changed):
		_game.state_changed.disconnect(_on_state_changed)
	# The menu may have been rebuilt behind the overlay, so the entry is found again by name.
	var opener: Control = _opener if is_instance_valid(_opener) and not _opener.is_queued_for_deletion() else null
	if opener == null:
		for candidate: Node in get_tree().root.find_children("OpenBounties", "Button", true, false):
			if not candidate.is_queued_for_deletion():
				opener = candidate
	var layer := get_parent()
	layer.get_parent().remove_child(layer)
	layer.queue_free()
	if opener != null and opener.is_inside_tree():
		opener.grab_focus.call_deferred()


func _on_state_changed(model: Dictionary) -> void:
	if String(model.get("app_state", "")) != "MENU":
		close()
		return
	# A command publishes state itself and is rendered once, by `_send`: a second rebuild in the
	# same frame would forget which button had the keyboard.
	if not _sending:
		_render(model)


## The menu behind the overlay never takes the keyboard.
func _on_focus_changed(control: Control) -> void:
	if control != null and not is_ancestor_of(control):
		_focus_default.call_deferred()


## Deferred focus: the control may have been rebuilt away in the meantime.
func _grab(control: Variant) -> void:
	if is_instance_valid(control) and (control as Control).is_inside_tree():
		(control as Control).grab_focus()


func _focus_default() -> void:
	if not is_inside_tree():
		return
	var owner := get_viewport().gui_get_focus_owner()
	if owner == null or not is_ancestor_of(owner):
		(_tabs[_tab] as Button).grab_focus()


func _build() -> void:
	var dim := ColorRect.new()
	dim.color = VoidTokens.STONE_DEEP
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dim)
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side: String in ["left", "right"]:
		margin.add_theme_constant_override("margin_" + side, 120)
	margin.add_theme_constant_override("margin_top", 32)
	margin.add_theme_constant_override("margin_bottom", 32)
	add_child(margin)
	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 14)
	margin.add_child(root)

	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 14)
	root.add_child(header)
	for tab: StringName in [&"bounties", &"milestones", &"merchant"]:
		var button := _widgets._button("VOID MERCHANT" if tab == &"merchant" else String(tab).to_upper(), _select.bind(tab))
		button.name = "Tab_%s" % tab
		button.custom_minimum_size = Vector2(185.0, 52.0)
		_tabs[tab] = button
		header.add_child(button)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	header.add_child(spacer)
	_wallet = _widgets.styled_label("", &"HeadingLabel")
	_wallet.name = "BountyWallet"
	header.add_child(_wallet)
	var close_button := _widgets._button("CLOSE  Esc", close)
	close_button.name = "CloseBounties"
	close_button.icon = Widgets.icon("leave")
	close_button.add_theme_constant_override("icon_max_width", 24)
	header.add_child(close_button)

	var scroll := ScrollContainer.new()
	scroll.name = "BountyScroll"
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	root.add_child(scroll)
	_body = VBoxContainer.new()
	_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_body.add_theme_constant_override("separation", 12)
	scroll.add_child(_body)
	_status = _widgets.styled_label("", &"MutedLabel")
	_status.name = "BountyStatus"
	root.add_child(_status)


func _select(tab: StringName) -> void:
	if tab != _tab:
		_notice = ""
	_confirm_revision = -1
	_tab = tab
	_render(_game.get_read_model())


## Rebuilds only when the shown values changed, and keeps the focused command by name.
func _render(model: Dictionary) -> void:
	var board: Dictionary = model.get("bounty_board", {})
	var milestones: Array = model.get("milestones", [])
	_status.text = String(model.get("save_notice", "")) if _notice.is_empty() else _notice
	var shown: Array = [_tab, _confirm_revision, board, milestones, model.get("profile_revision")]
	if shown == _shown or board.is_empty():
		return
	_shown = shown.duplicate(true)
	_wallet.text = "%d gold  ·  %d cogs" % [board["gold"], board["cogs"]]
	for tab: StringName in _tabs:
		(_tabs[tab] as Button).theme_type_variation = &"PrimaryButton" if tab == _tab else &"Button"
	var owner := get_viewport().gui_get_focus_owner() if is_inside_tree() else null
	var focused := String(owner.name) if owner != null and _body.is_ancestor_of(owner) else ""
	for child: Node in _body.get_children():
		_body.remove_child(child)
		child.queue_free()
	if _tab == &"bounties":
		_render_bounties(model, board)
	elif _tab == &"merchant":
		_render_merchant(model, board)
	else:
		_render_milestones(milestones)
	if focused != "":
		var again := _body.find_child(focused, true, false) as Button
		if again != null and not again.disabled:
			_grab.call_deferred(again)
		else:
			_focus_default.call_deferred()


func _render_bounties(model: Dictionary, board: Dictionary) -> void:
	var character := StringName(model.get("selected_character_id", ""))
	var revision := int(model.get("profile_revision", -1))
	for index: int in board["cards"].size():
		var card: Dictionary = board["cards"][index]
		var row := _card_row("Bounty_%d" % index)
		var text := VBoxContainer.new()
		text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(text)
		var title := _widgets.styled_label(card["text"], &"HeadingLabel")
		title.name = "BountyText"
		title.add_theme_font_size_override("font_size", 22)
		text.add_child(title)
		if card["spent"]:
			continue
		var bar := _widgets._bar(float(card["progress"]) / maxf(1.0, float(card["target"])), VoidTokens.GOLD, 12.0)
		bar.name = "BountyProgress"
		text.add_child(bar)
		text.add_child(_widgets.styled_label("%d / %d   ·   Reward %d gold, %d cogs" % [
			card["progress"], card["target"], card["gold"], card["cogs"]], &"MutedLabel"))
		if card["rematch"] and model.has("loop"):
			row.add_child(_command("Rematch_%d" % index, "FIGHT BOSS",
				_rematch.bind(StringName(card["area_id"])), false))
		# CLAIM and the paid REROLL keep their own places: the second click or Enter after a
		# claim must never find something that spends gold under the pointer.
		if card["complete"]:
			row.add_child(_command("Claim_%d" % index, "CLAIM",
				_send.bind(&"claim", String(card["id"]), character, revision), false))
		else:
			row.add_child(_empty_place())
		if card["complete"] or card["spent"] or not board["can_reroll"]:
			row.add_child(_empty_place())
		else:
			var token := int(model.get("merchant", {}).get("tokens", 0)) > 0
			var caption := "REROLL  ·  1 TOKEN" if token else "REROLL  ·  %d GOLD" % board["reroll_cost"]
			var reroll := _command("Reroll_%d" % index, caption,
				_send.bind(&"reroll", String(card["id"]), character, revision),
				not token and int(board["gold"]) < int(board["reroll_cost"]))
			reroll.gui_input.connect(_swallow_double_click.bind(reroll))
			row.add_child(reroll)
	var claimed := int(board["claimed_total"])
	_body.add_child(_widgets.styled_label("MILESTONE CHESTS  ·  next in %d claim(s)" %
		(BountyBoard.CLAIMS_PER_CHEST - claimed % BountyBoard.CLAIMS_PER_CHEST), &"EyebrowLabel"))
	var strip := HBoxContainer.new()
	strip.name = "ChestQueue"
	strip.add_theme_constant_override("separation", 10)
	_body.add_child(strip)
	if board["chests"].is_empty():
		strip.add_child(_widgets.styled_label("No chest waiting.", &"MutedLabel"))
	var numbered := 0
	for index: int in board["chests"].size():
		var chest: Dictionary = board["chests"][index]
		var named := String(chest["label"])
		numbered += int(named.is_empty())
		var open_chest := _command("Chest_%d" % index, "OPEN CHEST %d" % numbered if named.is_empty() else
				"OPEN  ·  " + named.to_upper(),
			_send.bind(&"open_chest", String(chest["chest_id"]), character, revision),
			board["pack_full"])
		# The next chest moves under the pointer: a double click opens one.
		open_chest.gui_input.connect(_swallow_double_click.bind(open_chest))
		strip.add_child(open_chest)
	for area_name: String in board["first_clear_waiting"]:
		var waiting := _widgets.styled_label("%s first-clear item is waiting for a free place." % area_name, &"MutedLabel")
		waiting.name = "FirstClearWaiting"
		_body.add_child(waiting)
	if int(board["pending_chests"]) > 0:
		_body.add_child(_widgets.styled_label("%d more waiting for a free place." % board["pending_chests"], &"MutedLabel"))
	if board["pack_full"] and not board["chests"].is_empty():
		var full := _widgets.styled_label("Pack full. Free a slot to open a chest; it stays queued.", &"MutedLabel")
		full.name = "ChestPackFull"
		_body.add_child(full)
	elif not board["chests"].is_empty():
		_body.add_child(_widgets.styled_label("Void Threshold first clear grants Gold. Other chests grant Silver.", &"MutedLabel"))


func _render_milestones(rows: Array) -> void:
	var done := rows.filter(func(row: Dictionary) -> bool: return row["done"] or row["earlier"]).size()
	_body.add_child(_widgets.styled_label("%d of %d reached" % [done, rows.size()], &"EyebrowLabel"))
	var grid := GridContainer.new()
	grid.name = "MilestoneGrid"
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 24)
	grid.add_theme_constant_override("v_separation", 4)
	_body.add_child(grid)
	var ordered := rows.filter(func(row: Dictionary) -> bool: return not row["done"] and not row["earlier"])
	ordered.append_array(rows.filter(func(row: Dictionary) -> bool: return row["earlier"]))
	ordered.append_array(rows.filter(func(row: Dictionary) -> bool: return row["done"]))
	for row: Dictionary in ordered:
		var parts: PackedStringArray = []
		if row["gold"] > 0:
			parts.append("%d gold" % row["gold"])
		if row["cogs"] > 0:
			parts.append("%d cogs" % row["cogs"])
		var line := "%s   ·   %s" % [row["label"], ", ".join(parts)]
		if row["done"]:
			line = "DONE   " + line
		elif row["earlier"]:
			line = "EARLIER   %s   ·   reached before milestones, no reward" % row["label"]
		elif row["target"] > 0:
			line += "   (%d / %d)" % [row["progress"], row["target"]]
		# Focusable so the list scrolls from the keyboard.
		var label := _widgets.styled_label(line, &"MutedLabel" if row["done"] or row["earlier"] else &"BodyLabel")
		label.name = String(row["id"]).replace(".", "_")
		label.focus_mode = Control.FOCUS_ALL
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_child(label)


func _card_row(node_name: String) -> HBoxContainer:
	var panel := PanelContainer.new()
	panel.name = node_name
	var box := StyleBoxFlat.new()
	box.bg_color = VoidTokens.PANEL_RAISED
	box.border_color = VoidTokens.PANEL_EDGE
	box.set_border_width_all(1)
	box.set_corner_radius_all(VoidTokens.RADIUS_PANEL)
	box.set_content_margin_all(16.0)
	panel.add_theme_stylebox_override("panel", box)
	_body.add_child(panel)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	panel.add_child(row)
	return row


func _command(node_name: String, caption: String, action: Callable, disabled: bool) -> Button:
	# Deferred: the command rebuilds this button. One activation per built button.
	var button := _widgets._button(caption, action.call_deferred)
	button.pressed.connect(button.set_disabled.bind(true))
	button.name = node_name
	button.custom_minimum_size = Vector2(230.0, 52.0)
	button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	Widgets.set_disabled(button, disabled)
	return button


## One scoped command. The status line always speaks for the latest one.
func _send(operation: StringName, id: String, character: StringName, revision: int) -> void:
	_notice = ""
	_confirm_revision = -1
	_sending = true
	var result := _game.bounty_command(operation, id, character, revision)
	_sending = false
	if not result.accepted:
		_notice = _game.last_message if result.reason == &"rejected" else "Not available right now. Try again."
	elif operation == &"merchant":
		_notice = "Stock refreshed." if id.ends_with(":-1") else (
			"Reroll token added." if id.ends_with(":2") else "Item added to your Pack.")
	elif operation == &"open_chest":
		_notice = "Chest opened. Its %s item is in your Pack." % ("Gold" if id == "first_clear_area_08" else "Silver")
	if not is_inside_tree():
		return
	_shown = []
	_render(_game.get_read_model())
	if result.accepted and operation != &"open_chest":
		# A new card took this place: leave the keyboard on something that spends nothing.
		_grab.call_deferred(_tabs[_tab])


func _swallow_double_click(event: InputEvent, button: Button) -> void:
	if event is InputEventMouseButton and (event as InputEventMouseButton).double_click:
		button.accept_event()


func _empty_place() -> Control:
	var place := Control.new()
	place.custom_minimum_size = Vector2(230.0, 52.0)
	place.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return place


## T15: select the cleared area and fight its boss again.
func _rematch(area: StringName) -> void:
	var game := _game
	close()
	if game.select_area(area).accepted:
		game.start_boss_rematch(int(game.get_read_model().get("profile_revision", -1)))


func _preview_refresh(revision: int) -> void:
	if not is_inside_tree():
		return
	_confirm_revision = revision
	_render(_game.get_read_model())
	_grab.call_deferred(_body.find_child("CancelRefresh" if revision >= 0 else "Refresh", true, false))


func _render_merchant(model: Dictionary, board: Dictionary) -> void:
	var shop: Dictionary = model.get("merchant", {})
	if shop.get("serial", 0) == 0:
		_body.add_child(_widgets.styled_label("Clear Area 02 to unlock the Void Merchant.", &"BodyLabel"))
		return
	var character := StringName(model.selected_character_id)
	var revision := int(model.profile_revision)
	var refresh := _card_row("Rotation")
	var confirming := _confirm_revision == revision
	var line := "Free refresh in %d Farm cycles  ·  Replaces unsold stock" % shop.remaining
	if confirming:
		line = "Replace all unsold stock and restart the 10-cycle timer?"
	var label := _widgets.styled_label(line, &"BodyLabel")
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	refresh.add_child(label)
	if confirming:
		refresh.add_child(_command("ConfirmRefresh", "PAY %d GOLD" % shop.refresh,
			_send.bind(&"merchant", "%d:-1" % shop.serial, character, revision), false))
		refresh.add_child(_command("CancelRefresh", "CANCEL", _preview_refresh.bind(-1), false))
		return
	refresh.add_child(_command("Refresh", "REFRESH  ·  %d GOLD" % shop.refresh,
		_preview_refresh.bind(revision), board.gold < shop.refresh))
	for slot: int in shop.offers.size():
		var offer: Dictionary = shop.offers[slot]
		var row := _card_row("Stock_%d" % slot)
		var text := VBoxContainer.new()
		text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(text)
		if not offer.has("price"):
			text.add_child(_widgets.styled_label(offer.reason, &"MutedLabel"))
			continue
		if slot != 2:
			# The name "gloves" can be a weapon family or wearable slot.
			# Resolve registered wearable identity by template, not the ambiguous display name.
			# Reuse Pack's exact template/tier/quality icon and its honest missing-art fallback.
			var slot_hint := Wearables.slot_of(StringName(offer.template_id))
			if slot_hint == &"":
				slot_hint = &"weapon"
			var look := Pack.View._typed_look({"template_id": offer.template_id,
				"quality_id": offer.quality, "tier": offer.tier}, String(slot_hint))
			var icon := GearIcon.create(look, 56.0)
			icon.name = "ItemIcon"
			icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			row.add_child(icon)
			row.move_child(icon, 0)
		var title := "Bounty reroll token  ·  %d / 3" % shop.tokens
		var detail := "Your next reroll uses one token in place of gold."
		if slot != 2:
			title = ItemNames.of(offer.template_id)
			var stats: PackedStringArray = []
			for roll: Dictionary in offer.main + offer.affixes:
				stats.append("%s%s %s" % ["Affix  " if roll.has("affix_id") else "",
					Pack.View._stat_name(roll.stat_id), Pack.View._stat_amount(roll.stat_id, roll.kind, roll.value)])
			detail = "     ".join(stats)
		var heading := _widgets.styled_label(title, &"HeadingLabel")
		heading.add_theme_font_size_override("font_size", VoidTokens.FONT_ITEM_NAME if slot != 2 else 22)
		heading.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		text.add_child(heading)
		if slot != 2:
			var facts := _widgets.styled_label("Tier %d · %s" % [offer.tier, offer.quality.capitalize()], &"BodyLabel")
			facts.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			facts.add_theme_font_size_override("font_size", VoidTokens.FONT_UI_BODY)
			text.add_child(facts)
		var values := _widgets.styled_label(detail, &"BodyLabel")
		values.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		text.add_child(values)
		var caption := "BUY  ·  %d GOLD" % offer.price
		if offer.reason != "":
			caption = offer.reason.to_upper()
			if not offer.sold:
				values.text += "    ·    %d gold" % offer.price
		var buy := _command("Buy_%d" % slot, caption,
			_send.bind(&"merchant", "%d:%d" % [shop.serial, slot], character, revision), offer.reason != "")
		buy.gui_input.connect(_swallow_double_click.bind(buy))
		row.add_child(buy)
